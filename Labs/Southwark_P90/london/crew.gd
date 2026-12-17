extends "res://scripts/route.gd"

var district
var zoom=1.
var view_mix=0.
var focus:Vector3
var reach=8.
var original_size=false
var heights=[]
var centre:Vector2
var direction:Vector2
const IDS=[Member.Rig.TOM_ID,Member.Rig.ARTHUR_ID,Member.Rig.CHLOE_ID,Member.Rig.CALLUM_ID]

func _ready():
	london=true
	comparing=true
	tutorial_shown=true
	level.free()
	level=preload("res://london/street.gd").new()
	if not ResourceLoader.exists("res://fork.tscn"):
		if not ProjectSettings.load_resource_pack("res://london/.borough.zip",false):
			push_error("Missing Borough street pack. Run london/Build-Borough.ps1")
			get_tree().quit(1)
			return
	# The district's older walker textures are outside the P90 editor UID cache.
	for file in ["crew_young_man_young_man_3d_model_metallic-young_man_3d_model_roughness.jpg","crew_young_man_tripo_node_1ba5ad2e-ea34-43ec-a957-cc9556346341_Normal_Bake.jpg"]:
		var path="res://assets/people/"+file
		var cfg=ConfigFile.new()
		if cfg.load(path+".import")==OK:
			var uid=ResourceUID.text_to_id(cfg.get_value("remap","uid"))
			if not ResourceUID.has_id(uid):ResourceUID.add_id(uid,path)
	district=load("res://fork.tscn").instantiate()
	district.process_mode=Node.PROCESS_MODE_DISABLED
	add_child(district)
	district.tank.hide()
	district.walker.hide()
	district.camera.current=false
	for node in district.get_children():
		if node is CanvasLayer or node is Control:node.hide()
	district.street._vehicle(district.point(-1.,23.),level.ROAD,"estate")
	district.kit.flush()
	level.district=district
	tank_pos=level.at(-1.,16.)
	tank_yaw=level.ROAD
	tank.rotation.y=tank_yaw
	centre=level.at(.35,18.12)
	direction=level.at(1.,.06).normalized()
	super._ready()
	get_window().title="Borough  |  London Squad"
	team.clear()
	for id in IDS:team.append(roster.filter(func(r):return r.id==id)[0])
	launch()
	mounted=false
	note_time=0.
	vision.hide()
	level.park(tank_pos,tank_yaw,true)
	for i in 4:
		var m=squad[i]
		m.p=level.at(2.30,21.35-i*2.1)
		m.dir=direction
		m.root.show()
		m.draw(level,i==lead,1./60.,false)
		m.tag.font_size=30
		m.tag.pixel_size=.0075
		var crown=0.
		for part in m.rig.avatar.find_children("*","MeshInstance3D",true,false):
			if part.skin!=null:crown=maxf(crown,part.mesh.get_aabb().end.y)
		heights.append(crown)
		print("LONDON ",m.hotkey," ",m.rig.avatar.name," ",m.p," scale ",m.rig.avatar.scale)
	camera_step(1.)
	ui.refresh()
	if "--verify-london" in OS.get_cmdline_user_args():
		tests=true
		verifier=preload("res://london/check.gd").new()
		verifier.run(self)

func toggle_size():
	original_size=not original_size
	for m in squad:
		var rig=m.rig
		var factor=1. if original_size else Member.Rig.visual_scale(m.row.id)
		rig.avatar.scale=Vector3.ONE*factor
		for i in rig.gear.size():
			var item=rig.gear[i]
			item.avatar_scale=factor
			rig.carry.stored[i].mesh=null
			if not item.skin.is_empty():
				var key=item.skin
				item.skin=""
				item.show_kind(key)
		rig.carry.refresh(rig)

func _unhandled_input(e):
	if e is InputEventMouseButton and not inventory and not ui.crowd_panel.opened:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed:zoom=clampf(zoom*(.9 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.111111),.52,1.37)
			return
		if e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:comparing=false
	if e is InputEventKey and e.pressed and not e.echo and not inventory and not ui.crowd_panel.opened:
		if e.keycode==KEY_T and comparing:
			toggle_size()
			return
		if e.keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_C,KEY_Q,KEY_E,KEY_R,KEY_SPACE]:comparing=false
	super._unhandled_input(e)

func step_game(dt):
	if comparing:
		if held(KEY_W) or held(KEY_A) or held(KEY_S) or held(KEY_D):comparing=false
	if comparing:
		note_time=0.
		for i in 4:
			var m=squad[i]
			m.draw(level,m==active(),dt,false)
			m.tag.text+="\n%d cm"%roundi(heights[i]*m.rig.avatar.scale.y*100.)
			m.tag.position.y=2.55
		camera_step(dt)
		ui.refresh()
		return
	super.step_game(dt)

func camera_step(dt):
	if deck:return
	var response=1.-exp(-dt*7.)
	view_mix=lerpf(view_mix,0. if comparing else 1.,response)
	var p=centre.lerp(tank_pos if mounted else active().p,view_mix)
	var offset=Vector2(6.5,3.55).lerp(Vector2(12.,16.) if mounted else Vector2(8.7,11.5),view_mix)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL if comparing else Camera3D.PROJECTION_PERSPECTIVE
	if comparing:cam.size=9.*zoom
	focus=focus.lerp(level.world(p,lerpf(1.06,.72,view_mix)),response)
	var towards=direction if comparing else level.at(.17,1.).normalized()
	# Tilt toward overhead as the camera approaches the building on the near side.
	# Keep the same distance to the focus and zoom using the lens.
	var limit=offset.x
	for i in range(1,17):
		var q=Vector2(focus.x,focus.z)+towards*(i*offset.x/16.)
		if district.roadbed.edge(Vector3(q.x,0,q.y)) < -1.1:
			limit=maxf(.65,(i-1)*offset.x/16.)
			break
	reach=minf(limit,lerpf(reach,limit,response))
	var dy=sqrt(maxf(0.,offset.length_squared()-reach*reach))
	cam.fov=lerpf(cam.fov,lerpf(46.,42.,view_mix)*zoom,response)
	cam.position=focus+Vector3(towards.x*reach,dy,towards.y*reach)
	cam.look_at(focus)
	district.camera.global_transform=cam.global_transform
	district.walker.position=level.world(p)
	district.on_foot=not mounted
	district.tank.position=tank.position
	district.cover.step(district,dt)
	guide.hide()
	for m in squad:m.tag.visible=not mounted
	if swarm:swarm.update_visibility()

func mount_change():
	var before=mounted
	super.mount_change()
	if mounted==before:return
	level.park(tank_pos,tank_yaw,not mounted)
	toast("전차 탑승   ·   WASD 주행    E 하차" if mounted else "분대 하차   ·   F1–F4 대원 선택")
