extends "res://squad/p90/route.gd"

const IDS=[Member.Rig.TOM_ID,Member.Rig.ARTHUR_ID,Member.Rig.CHLOE_ID,Member.Rig.CALLUM_ID]
var district
var original_size=true

class BoroughUI:
	extends "res://squad/p90/interface.gd"
	func _draw():
		# The native tank HUD stays visible while driving. F6 also works while paused.
		if g.mounted and not (crowd_panel.opened or g.inventory or help_open or g.lost):
			clicks.clear()
			return
		super._draw()

func _ready():
	london=true
	tutorial_shown=true
	ui.free()
	ui=BoroughUI.new()
	district=get_parent()
	# Keep each factory paint variant, sharing one material per finish.
	var paints={}
	for car in district.crowd.parked:
		if not car.node.has_meta("wren"):continue
		for part in car.deform:
			if part.name not in ["Wren_Body","Wren_Glass"]:continue
			var original=part.material_override
			if not paints.has(original):
				var finish=original.duplicate(false)
				finish.shader=preload("res://squad/wren_body.gdshader") if part.name=="Wren_Body" else preload("res://squad/wren_glass.gdshader")
				paints[original]=finish
			part.material_override=paints[original]
	set_physics_process(false)
	set_process_unhandled_input(false)
	tank=district.tank
	cam=district.camera
	level=preload("res://squad/street.gd").new()
	level.district=district
	add_child(level)
	level.build()
	sync_tank()
	roster=read("roster").rows
	damage_table=read("combat_hits_trial")
	wound_rng.randomize()
	fault_rng.randomize()
	for id in IDS:team.append(roster.filter(func(row):return row.id==id)[0])
	add_child(guide)
	guide.hide()
	vision.setup(cam)
	add_child(feedback)
	var layer=CanvasLayer.new()
	layer.layer=12
	add_child(layer)
	layer.add_child(ui)
	ui.setup(self)
	add_child(markers)
	markers.setup(self)
	launch()
	note_time=0.
	for m in squad:
		m.tag.pixel_size=.0075
		m.tag.render_priority=118
		print("SQUAD RIG ",m.row.id," ",m.rig.avatar.scale)

func held(key):
	return district._held(key)

func camera_step(_dt):
	if mounted:
		vision.hide()
	else:
		level.eye_height=1.68-.31*active().crouch
		vision.refresh(level,active())
		for m in squad:
			m.tag.visible=m==active() or visible_from(active(),m.p)
	swarm.update_visibility()

# Use the same camera pick and second line-of-fire check as Borough's solo officer.
# Only the combat controller consumes a cartridge and rolls spread / faults.
func sight_surface(cursor:Vector2):
	var eye=cam.project_ray_origin(cursor)
	var ray=cam.project_ray_normal(cursor)
	var ground=Plane(Vector3.UP,-.002).intersects_ray(eye,ray)
	var target=level.street_hit(eye,ground if ground!=null else eye+ray*160.,true)
	if not target and ground!=null:target={"type":"street","point":ground,"normal":Vector3.UP}
	var lamp=district.fixture_damage.under_cursor(eye,ray)
	if lamp and (not target or target.type not in ["body","car_glass"] or eye.distance_to(lamp.point)<=eye.distance_to(target.point)+.18):
		return lamp
	return target

func surface_contact(m,target,cursor,spread):
	var goal:Vector3
	var selected={}
	if target>=0:
		goal=level.world(swarm.units[target].p,1.1)
	else:
		selected=sight_surface(cursor)
		if not selected:return {}
		goal=selected.point
	var source=level.world(m.p,1.35-.34*m.crouch)
	var delta=goal-source
	if delta.length_squared()<.01:return {}
	var direction=delta.normalized().rotated(Vector3.UP,-spread)
	# For AI fire a missed shot can continue to the facade behind the zombie.
	var limit=maxf(32.,delta.length()+.25) if target>=0 else delta.length()+.25
	var hit=district.surface_hits.pick(source,direction,limit,true,true)
	if target>=0:
		var fixture=district.fixture_damage.along(source,direction,source.distance_to(hit.point) if hit else limit)
		if fixture and district.fixture_damage.clear_to(source,fixture.fixture,true):hit=fixture
	if selected.has("fixture"):
		var f=selected.fixture
		var blocked=hit and hit.type in ["blocked","body","car_glass"] and source.distance_to(hit.point)+.18<delta.length()
		if not blocked and absf(sin(spread))*delta.length()<=f.radius and district.fixture_damage.clear_to(source,f,true):
			hit=selected
	if hit and hit.type!="street":hit.distance=Vector2(hit.point.x,hit.point.z).distance_to(m.p)
	return hit

func surface_damage(hit,kind):
	if hit.type=="blocked":return
	var hits=district.surface_hits
	hits.apply(hit,hits.Mode.PISTOL if kind=="pistol" else hits.Mode.RIFLE)

func sync_tank():
	tank_pos=Vector2(tank.position.x,tank.position.z)
	tank_yaw=tank.rotation.y
	tank_speed=district.speed
	level.sync_vehicles()

func drive(dt):
	engine_noise-=dt
	if absf(tank_speed)>.1 and engine_noise<=0.:
		swarm.noise(tank_pos,70.,false)
		engine_noise=2.

func crush():
	# P90 has already applied the hit. Borough handles track resistance.
	pass

func mount_change():
	district.pending_mount=true

func can_board():
	if active().p.distance_to(tank_pos)>5.:return false
	for m in squad:
		if m.grabber>=0 or (m.hp<=0 and m.down>0):
			toast("붙잡히거나 쓰러진 동료를 먼저 구조하세요")
			return false
		if m.hp>0 and m.p.distance_to(tank_pos)>8.:
			toast("분대 합류 대기 중")
			return false
	return true

func board():
	super.mount_change()
	vision.hide()
	release_controls()
	level.park(tank_pos,tank_yaw,false)
	for m in squad:
		m.v=Vector2.ZERO
		m.post=""
		m.focus=null
		m.aim=false
		m.rig.marker_visible=false
	swarm.update_visibility()

func disembark(exit_point:Vector3)->bool:
	var start=Vector2(exit_point.x,exit_point.z)
	var forward=Vector2.UP.rotated(-tank_yaw)
	var side=forward.rotated(PI*.5)
	if (start-tank_pos).dot(side)<0:side=-side
	var spots=[]
	for x in [0.,1.65,3.3,-5.10,-6.75]:
		for z in [0.,-1.65,1.65,-3.3,3.3,-4.95,4.95]:
			var p=start+side*x+forward*z
			if touches_tank(p) or not level.clear(p,.37):continue
			var pose=Transform3D(Basis.IDENTITY,Vector3(p.x,0.,p.y))
			if not district._clear(district.foot,district.foot_col,pose):continue
			if swarm.units.any(func(zombie):return zombie.hp>0 and zombie.p.distance_squared_to(p)<.6):continue
			spots.append(p)
			if spots.size()==4:break
		if spots.size()==4:break
	if spots.size()!=4:return false
	level.park(tank_pos,tank_yaw,true)
	mounted=false
	release_controls()
	formation.heading=forward
	watch.mode=""
	watch.lead=-1
	for j in 4:
		var m=squad[(lead+j)%4]
		m.p=spots[j]
		m.gait_velocity=Vector2.ZERO
		m.dir=forward
		m.v=Vector2.ZERO
		m.focus=null
		m.check=0.
		m.stride=0.
		m.danger=INF
		m.root.show()
		m.draw(level,m==active(),1./60.,false)
		m.root.reset_physics_interpolation()
	for z in swarm.units:
		# A tank sighting is a location clue, not a lock on the new leader.
		z.target=-1
		z.seen=-1
		z.wind=-1.
		if z.state=="chase":z.state="search"
	toast("분대 하차   ·   F1–F4 지휘 전환    C 은신    E 탑승")
	return true

func coax_fire():
	var ray=-district.tip_node.global_basis.z
	ray=ray.slide(Vector3.UP).normalized()
	var origin=tank.global_position+Vector3.UP*1.28+ray*1.48
	var end=origin.distance_to(district.coax.visual_target)
	var hits=[]
	for i in swarm.units.size():
		var z=swarm.units[i]
		if z.hp<=0:continue
		var q=level.world(z.p)-origin
		var along=q.dot(ray)
		if along<0. or along>=end or absf(q.x*ray.z-q.z*ray.x)>.32:continue
		hits.append([along,i])
	hits.sort_custom(func(a,b):return a[0]<b[0])
	for hit in hits.slice(0,district.coax.capacity):
		swarm.damage(hit[1],100,Vector2(ray.x,ray.z)*2.)
		district.coax.last_count+=1
		district.coax.kills+=1
		if district.coax.last_count==district.coax.capacity:district.coax.visual_target=origin+ray*hit[0]
	swarm.noise(tank_pos,80.,false)
