extends RefCounted
var blocks=[]
var pieces=preload("res://scripts/rubble_physics.gd").new()


# The player controller owns steering and propulsion. Only its concrete contacts
# are solved by this finite-mass horizontal body, with feedback on the next tick.
class Divider extends RigidBody3D:
	var feet:PackedVector3Array
	func _integrate_forces(state:PhysicsDirectBodyState3D):
		# Planar lab road. Limit solver penetration without changing pivot or spin.
		var pose=state.transform
		var low=0.
		for q in feet:
			low=minf(low,(pose*q).y)
		if low<-.0004:
			pose.origin.y-=low
			state.transform=pose

const DIVIDER=256
const CONTACT=512
const ROAD=32
var proxy:RigidBody3D
var last_v:=Vector3.ZERO
var last_turn:=0.
var linked=false
var loss:=0.
var resistance:=0.
var total_reaction:=0.
var max_reaction:=0.
var contacts:=0
var footprint_timer:=0.
var blocked_axis=Vector3.ZERO
var jam=null

func connect_player(g):
	proxy=RigidBody3D.new()
	proxy.name="ConcreteContact"
	proxy.mass=g.inertia.mass_kg
	proxy.inertia=Vector3.ONE*g.inertia.yaw_inertia
	proxy.custom_integrator=true
	proxy.can_sleep=false
	proxy.axis_lock_linear_y=true
	proxy.axis_lock_angular_x=true
	proxy.axis_lock_angular_z=true
	proxy.collision_layer=CONTACT
	proxy.collision_mask=DIVIDER
	proxy.contact_monitor=true
	proxy.max_contacts_reported=20
	var col=CollisionShape3D.new()
	col.shape=g.hull_col.shape
	proxy.add_child(col)
	proxy.physics_material_override=PhysicsMaterial.new()
	proxy.physics_material_override.friction=.46
	g.add_child(proxy)
	reset(g)

func reset(g):
	if not proxy: return
	linked=false
	jam=null
	proxy.transform=g.tank.transform*g.hull_col.transform
	proxy.linear_velocity=Vector3.ZERO
	proxy.angular_velocity=Vector3.ZERO
	resistance=0.
	loss=0.

func feed(g,start:Vector3,old_yaw:float,travel:Vector3,angle:float,dt:float):
	if not is_equal_approx(proxy.mass,g.inertia.mass_kg):
		proxy.mass=g.inertia.mass_kg
		proxy.inertia=Vector3.ONE*g.inertia.yaw_inertia
	var pose=Transform3D(Basis(Vector3.UP,old_yaw),start)*g.hull_col.transform
	if not linked or proxy.position.distance_squared_to(pose.origin)>.000001 or absf(angle_difference(proxy.rotation.y,old_yaw))>.0002:
		proxy.transform=pose
	last_v=travel/dt
	last_turn=angle/dt
	proxy.linear_velocity=last_v
	proxy.angular_velocity=Vector3.UP*last_turn
	linked=true

func free_block(g,model,pos,yaw,sz,small):
	var rb=Divider.new()
	rb.name="RoadDivider" if small else "Jersey"
	rb.collision_layer=DIVIDER
	rb.collision_mask=CONTACT|ROAD|DIVIDER|g.Shared.WORLD|g.Shared.FOOT
	rb.mass=g.common.street_divider_mass if small else g.common.divider_mass
	rb.physics_material_override=PhysicsMaterial.new()
	rb.physics_material_override.friction=g.common.divider_static
	rb.physics_material_override.bounce=0.
	rb.linear_damp=.05
	rb.angular_damp=.65
	rb.continuous_cd=true
	var hull=ConvexPolygonShape3D.new()
	var ring=PackedVector3Array()
	for side in [-1.,1.]:
		for p in [Vector2(-.5,0),Vector2(.5,0),Vector2(.5,.29),Vector2(.255,1.),Vector2(-.255,1.),Vector2(-.5,.29)]:
			ring.append(Vector3(side*sz.x*.5,(p.y-.5)*sz.y,p.x*sz.z))
	hull.points=ring
	rb.feet=ring
	hull.margin=.004
	var col=CollisionShape3D.new()
	col.shape=hull
	rb.add_child(col)
	rb.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass=Vector3.DOWN*sz.y*.092
	rb.position=pos+Vector3.UP*sz.y*.5
	rb.rotation.y=yaw
	rb.set_meta("structure",blocks.size())
	g.add_child(rb)
	return rb

func add_street(g):
	for p in g.props:
		if p.node.get_meta("catalog","")!="Temporary_barrier" or p.lane: continue
		var size=p.node.get_meta("size")
		var body=free_block(g,p.node,p.origin,p.yaw,size,true)
		p.heavy_id=blocks.size()
		var cracks=g.kit.root(p.node,"Fractures",Vector3.ZERO)
		cracks.hide()
		var rect=g._rect(p.origin,size)
		blocks.append({"body":body,"node":p.node,"id":"Street","fixed":false,"small":true,"street":p,"hp":2,"size":size,"broken":false,"rect":rect,"cracks":cracks,"vel":Vector3.ZERO,"spin":0.,"cool":0.,"prev":Vector3.ZERO,"touch":false})
		sync_block(g,blocks.back(),true)

func sync_block(g,b,refresh):
	var rb=b.body
	b.node.transform=rb.transform.translated_local(Vector3.DOWN*b.size.y*.5)
	b.spin=rb.angular_velocity.y
	b.vel=rb.linear_velocity
	if b.small:
		b.street.origin=b.node.position
		b.street.yaw=b.node.rotation.y
	if refresh:
		var aabb=rb.transform*AABB(-b.size*.5,b.size)
		var rect=Rect2(aabb.position.x,aabb.position.z,aabb.size.x,aabb.size.z)
		if rect.position.distance_to(b.rect.position)>.18 or rect.size.distance_to(b.rect.size)>.18:
			b.rect=rect
			g.dirty_grid=true

func held(g,throttle):
	if jam==null: return false
	if (-g.tank.basis.z*throttle).dot(blocked_axis)<-.1:
		jam=null
		return false
	return true

func step(g,dt):
	footprint_timer-=dt
	var refresh=footprint_timer<=0.
	if refresh: footprint_timer=.16
	var touched=proxy.get_colliding_bodies() if linked else []
	var axis=-g.tank.basis.z
	if jam!=null:
		if jam.broken or jam.vel.length()>.22 or absf(axis.dot(blocked_axis))<.96 or g.tank.position.distance_squared_to(jam.body.position)>20.:
			jam=null
	loss=0.
	resistance=move_toward(resistance,0.,dt*3.)
	if linked and not g.on_foot and not g.life.disabled:
		# Read the solver's change in momentum, not a second scripted brake.
		var dv=proxy.linear_velocity-last_v
		var delta=dv.dot(axis)
		var correction=(proxy.position-g.tank.position).dot(axis)
		if not touched.is_empty() and absf(correction)>.0003 and absf(correction)<.25 and correction*last_v.dot(axis)<0.:
			g.tank.move_and_collide(axis*correction)
		if absf(delta)>.00005 and (not touched.is_empty() or dv.length()>.002):
			var before=g.speed
			var next=before+delta
			if before*next<0.: next=0.
			g.speed=clampf(next,-4.2,g.SPEED)
			loss=absf(before)-absf(g.speed)
			var impulse=absf(delta)*proxy.mass
			total_reaction+=impulse
			max_reaction=maxf(max_reaction,impulse)
			resistance=clampf(impulse/(dt*100000.),0.,1.)
			if loss>.08:
				g.inertia.obstacle_contact(before,g.speed,1.)
				g.life.impact(g,before,g.speed)
		var dw=proxy.angular_velocity.y-last_turn
		if absf(dw)>.0004:
			g.inertia.yaw_rate=clampf(g.inertia.yaw_rate+dw,-.48,.48)
	elif linked:
		reset(g)
	for b in blocks:
		if b.fixed or b.broken: continue
		var rb=b.body
		b.cool=maxf(0.,b.cool-dt)
		sync_block(g,b,refresh)
		var moving=rb.linear_velocity.length()>.09 or rb.angular_velocity.length()>.12
		var mu=g.common.divider_friction if moving else maxf(g.common.divider_friction,g.common.divider_static)
		if not is_equal_approx(rb.physics_material_override.friction,mu): rb.physics_material_override.friction=mu
		var now=touched.has(rb)
		# A body wedged between the player and a fixed object must not creep
		# through either collider while drive effort is held.
		if now and rb.linear_velocity.length()<.12 and absf(last_v.dot(axis))>.008:
			var motion=axis*signf(last_v.dot(axis))
			var query=PhysicsShapeQueryParameters3D.new()
			query.shape=rb.get_child(0).shape
			query.transform=rb.transform.translated(motion*.052)
			query.collision_mask=g.Shared.WORLD
			if not g.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				jam=b
				blocked_axis=motion
				g.speed=0.
				g.inertia.arrest()
				var overlap=-INF
				for pt in rb.feet: overlap=maxf(overlap,(g.tank.position-rb.transform*pt).dot(motion)+g.common.half_size().y)
				if overlap>0. and overlap<.45: g.tank.move_and_collide(-motion*(overlap+.003))
		if now and not b.touch and b.cool<=0.:
			var rel=last_v-b.prev
			var reduced=proxy.mass*rb.mass/(proxy.mass+rb.mass)
			var energy=.5*reduced*rel.length_squared()
			var units=2 if energy>g.common.divider_break_kj*1000. else (1 if energy>g.common.divider_crack_kj*1000. else 0)
			contacts+=1
			b.cool=.42
			if units>0:
				var point=rb.position+(g.tank.position-rb.position).normalized()*.36
				hit(g,rb,units,point)
		b.touch=now
		b.prev=rb.linear_velocity

func press(g,collision,arrival:float):
	# Only fixed, anchored structures enter the hard-stop controller.
	var n=collision.get_normal()
	var speed=absf(arrival*n.dot(g.tank.basis.z))
	var load=speed*sqrt(g.inertia.mass_kg/g.Motion.BASE_KG)
	hit(g,collision.get_collider(),2 if load>8. else (1 if load>2. else 0),collision.get_position())

# Low cover occupies its actual footprint in the game's top-down collision pass.
func cover(a:Vector3,d:Vector3,reach:float):
	var nearest={}
	for b in blocks:
		if b.fixed or b.broken: continue
		var local=b.body.to_local(a)
		local.y=0.
		var dir=b.body.basis.inverse()*d
		dir.y=0.
		var box=AABB(-b.size*.5,b.size)
		var q=box.intersects_segment(local,local+dir*reach)
		if q==null: continue
		var t=local.distance_to(q)
		if t>=nearest.get("distance",INF): continue
		var p=a+d*t
		p.y=b.size.y-.055
		nearest={"collider":b.body,"position":p,"distance":t}
	return nearest

func support(p):
	var node:Node3D=p.node
	if not p.has("bounds"):
		var pts=PackedVector3Array()
		var inverse=node.global_transform.affine_inverse()
		for m in node.find_children("*","VisualInstance3D",true,false):
			if not (m is MeshInstance3D or m is MultiMeshInstance3D): continue
			var box=m.get_aabb()
			var t=inverse*m.global_transform
			for j in 8: pts.append(t*box.get_endpoint(j))
		p.bounds=pts
	var lowest=0.
	for q in p.bounds: lowest=minf(lowest,(node.basis*q).y)
	node.position.y=p.origin.y-lowest+.002


var db=preload("res://scripts/prop_catalog.json").data

func build(g):
	pieces.setup(g)
	var course=g.get_tree().get_meta("lab_course",0)
	var demo=course in [4,14]
	make(g,Vector3(0,0,24) if demo else Vector3(7.35,0,35.7),false)
	make(g,Vector3(0,0,15) if demo else Vector3(7.35,0,40.),true)
	if course==14:
		var rb=blocks[0].body
		rb.rotation.x=PI*.5
		rb.position.y=.45
	add_street(g)
	g.kit.flush()

func make(g,pos,fixed):
	var id="Column" if fixed else "Jersey"
	var k=g.kit
	var node=k.root(g,id,pos)
	var size=Vector3(1.28,3.7,1.28) if fixed else Vector3(3.28,1.08,.86)
	var body=g._static(pos+Vector3.UP*size.y*.5,size,g.HARD) if fixed else free_block(g,node,pos,0.,size,false)
	body.set_meta("structure",blocks.size())
	body.set_meta("catalog",id)
	var hp=int(db.materials[id].hp)
	var cracks=k.root(node,"Fractures",Vector3.ZERO)
	cracks.hide()
	var obj={"small":false,"cool":0.,"prev":Vector3.ZERO,"touch":false,"id":id,"fixed":fixed,"hp":hp,"body":body,"node":node,"cracks":cracks,"vel":Vector3.ZERO,"spin":0.,"size":size,"broken":false,"rect":g._rect(pos,size)}
	blocks.append(obj)
	if fixed:
		k.box(node,Vector3.UP*.26,Vector3(1.28,.52,1.28),"cement")
		k.box(node,Vector3.UP*1.99,Vector3(.97,3.06,.97),"cement")
		k.box(node,Vector3.UP*3.57,Vector3(1.21,.26,1.21),"cement")
		for y in [.62,.93,2.25,3.35]: k.box(node,Vector3.UP*y,Vector3(.99,.034,.99),"665f54")
		for x in [-.37,.37]:
			for i in 5: k.cyl(node,Vector3(x,1.18+i*.39,.489),.035,.01,"57544b",Vector3(PI/2,0,0))
	else:
		for x in [-1.11,0,1.11]:
			k.box(node,Vector3(x,.083,0),Vector3(.87,.16,.85),"cement")
		k.box(node,Vector3.UP*.236,Vector3(3.28,.20,.86),"cement")
		k.box(node,Vector3.UP*.675,Vector3(3.28,.8,.395),"cement")
		for side in [-1,1]:
			k.box(node,Vector3(0,.44,side*.285),Vector3(3.27,.41,.164),"cement",Vector3(-side*.59,0,0))
			for i in 7:
				k.box(node,Vector3((i-3)*.445,.852,side*.202),Vector3(.244,.279,.014),"cb472c" if i%2 else "eee5ce",Vector3(0,0,-.31))
		for x in [-.92,.92]:
			k.box(node,Vector3(x,1.078,0),Vector3(.29,.015,.11),"493f35")
	var spall=k.root(cracks,"Spall",Vector3.ZERO)
	spall.hide()
	var surface=preload("res://scripts/concrete_finish.gd").new()
	surface.build(cracks,fixed)

func hit(g,body,value:int,at:Vector3,exploded=false):
	var b=blocks[body.get_meta("structure")]
	if b.broken or b.hp<=0 or value<=0: return
	b.hp=maxi(0,b.hp-value)
	if not b.cracks.visible:
		var v=at-b.node.position
		if b.fixed and absf(v.x)>absf(v.z): b.cracks.rotation.y=signf(v.x)*PI*.5
		elif v.z<0.: b.cracks.rotation.y=PI
	b.cracks.show()
	if b.fixed or b.hp>0: g._burst(at,6,Color("938d82"))
	if b.hp>0: return
	if b.fixed:
		b.cracks.get_node("Spall").show()
		return
	b.broken=true
	b.node.hide()
	b.body.collision_layer=0
	b.body.collision_mask=0
	b.body.freeze=true
	if b.small:
		b.street.hit=true
		b.street.hp=0.
	var scatter_at=b.body.position
	scatter_at.y=0.
	pieces.scatter(g,scatter_at,b.node.rotation.y,b.vel*.73,exploded,b.small)
	g.dirty_grid=true

func area(g,h):
	for b in blocks:
		if b.broken:continue
		var src:Vector3=h.point-h.dir*.1
		var center:Vector3=b.body.position
		var local:Vector3=b.body.to_local(h.point)
		var half:Vector3=b.size*.5
		var delta:=local-local.clamp(-half,half)
		var r:=Vector2(delta.x,delta.z).length()
		if r>g.blast.OUTER:continue
		var wall=g.flights.ray(src,center)
		if wall and wall.collider!=b.body:continue
		if b.fixed:
			if r<3.5:hit(g,b.body,1,wall.position if wall else center,true)
			continue
		var amount:float=g.blast.roll(r)
		if amount<=0.:continue
		var direction:Vector3=(center-h.point).slide(Vector3.UP).normalized()
		if direction.is_zero_approx():direction=h.dir.slide(Vector3.UP).normalized()
		var push:Vector3=direction*g.blast.strength(amount)*3.15*(2900./b.body.mass)
		var broken:bool=amount>=b.street.hp if b.small else r<=3.5
		if broken:
			b.vel+=push
			hit(g,b.body,b.hp,wall.position if wall else center,true)
		else:
			if b.small:b.street.hp-=amount
			b.body.apply_central_impulse(push*b.body.mass)
