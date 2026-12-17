extends "res://squad/verify.gd"
var prefix="pre" if "baseline" in OS.get_cmdline_user_args() else "post"
var scene
var stream
var recording=false

func sample():
	if not recording:return
	var s=scene.infantry
	var a=s.active()
	var c=scene.camera
	var view=c.get_global_transform_interpolated().affine_inverse()
	var q=view*a.root.get_global_transform_interpolated().origin
	var d=a.rig.pose_driver
	var hip=view*d.rig.get_global_transform_interpolated()*d.rig.get_bone_global_pose(d.rig.find_bone("Hips")).origin
	var fields=[Engine.get_physics_frames(),Engine.get_physics_interpolation_fraction(),q.x,q.y,hip.x,hip.y]
	for m in s.squad:
		fields.append_array([m.p.x,m.p.y,m.rig.avatar.rotation.y,m.v.length(),m.rig.anim.current_animation])
	stream.store_csv_line(PackedStringArray(fields))

func run(g):
	scene=g
	var tree=get_tree()
	tree.set_meta("recorded_keys",{})
	var s=g.infantry
	await wait_ticks(18)
	press(g,KEY_E)
	await wait_ticks(35)
	s.swarm.present=false
	s.swarm.hide()
	s.aim=true
	await wait_ticks(25)
	await shot(prefix+"_aim")
	stream=FileAccess.open(tree.get_meta("crew_dir").path_join(prefix+".csv"),FileAccess.WRITE)
	RenderingServer.frame_pre_draw.connect(sample)
	recording=true
	tree.set_meta("recorded_keys",{KEY_W:true})
	await wait_ticks(115)
	s.aim=false
	await wait_ticks(92)
	tree.set_meta("recorded_keys",{})
	await wait_ticks(40)
	recording=false
	stream.close()
	RenderingServer.frame_pre_draw.disconnect(sample)
	print("FIELD ",prefix," ",s.squad.map(func(m):return m.p))
	if prefix=="pre":
		tree.quit()
		return
	for z in s.swarm.units:z.hp=0
	var m=s.active()
	m.gun().worn=false
	m.gun().condition="전설"
	s.aim=false
	print("FIELD weapon ",m.kind()," ",m.gun().mags)
	for pos in [m.p,s.level.at(2.4,16.),s.level.at(-2.8,10.),s.level.at(3.3,3.),s.level.at(-3.,-4.)]:
		m.p=pos
		await wait_ticks(4)
		check_scene(g)
		if passed.size()==8:break
	print("FIELD surfaces ",passed," counts ",g.surface_hits.count)
	await shot("post_impacts")
	tree.quit(0 if passed.size()==8 else 1)

var passed={}
func fire(s,pixel):
	var m=s.active()
	m.cooldown=0.
	m.spread=0.
	var e=InputEventMouseButton.new()
	e.position=pixel
	e.button_index=MOUSE_BUTTON_LEFT
	e.device=61
	e.pressed=true
	s.get_viewport().push_input(e,true)
	s.handle_trigger(m)
	e.pressed=false
	s.get_viewport().push_input(e,true)

func check_point(g,point,kind):
	if passed.has(kind):return
	var s=g.infantry
	var m=s.active()
	var p=g.camera.unproject_position(point)
	if not get_viewport().get_visible_rect().has_point(p):return
	var h=s.surface_contact(m,-1,p,0.)
	if not h:return
	if h.type!=kind and not (kind=="pane" and h.type=="upper"):return
	var hits=g.surface_hits
	var start=m.gun().mags[0]
	if kind=="car_glass":
		var a=s.level.world(m.p,1.35)
		var stop=s.markers.surface(a,h.point+a.direction_to(h.point)*2.)
		print("FIELD laser to window delta m ",stop.distance_to(h.point))
		if stop.distance_to(h.point)<.015:passed.laser=true
	if not passed.has("jam"):
		var before=hits.count.duplicate()
		m.gun().fault=1.
		fire(s,p)
		m.gun().fault=0.
		if before==hits.count and start==m.gun().mags[0]:passed.jam=true
	var rounds=1
	if kind in ["pane","car_glass"]:rounds=3
	if kind=="lamp":rounds=ceili(h.fixture.hp/2.)
	var ok=true
	for j in rounds:
		fire(s,p)
		if m.gun().mags[0]!=start-j-1 or hits.last!=h.type:
			print("FIELD wrong event ",kind," ",hits.last," ",start,"->",m.gun().mags)
			return
		if kind=="pane":
			var a=h.face.apex
			var bit=1<<h.face.bays[h.index].slot
			var mask=a.upper_broken if h.type=="upper" else a.shattered
			if j==0:ok=ok and ((a.upper_cracks if h.type=="upper" else a.cracked)&bit)!=0
			ok=ok and ((mask&bit)!=0)==(j==2)
		elif kind=="lamp":
			ok=ok and h.fixture.dead==(j==rounds-1)
		else:
			# The AI may already have struck a different part of this same mesh.
			var scars=hits.surfaces.get(h.obj.get_instance_id(),[])
			var slot=scars.find_custom(func(entry):return entry.anchor.distance_to(h.local)<.01)
			if slot<0:return
			var chip=h.obj.get_instance_shader_parameter(hits.SLOTS[slot])
			print("FIELD ",kind," chip ",chip)
			ok=ok and chip!=null and int(chip.w)==(20 if kind=="body" else 30)+2*(j+1)
	print("FIELD ",h.type," ",rounds," ",ok," ",h.point)
	if ok:passed[kind]=true
	if ok and kind=="body":
		var a=s.squad[1]
		var old=a.p
		var old_dir=a.dir
		a.p=m.p
		a.gun().worn=false
		a.gun().condition="전설"
		press(g,KEY_F2)
		var n=a.gun().mags[0]
		fire(s,p)
		var chip=h.obj.get_instance_shader_parameter("chip_a")
		print("FIELD Arthur ",a.kind()," ",n,"->",a.gun().mags[0]," chip ",chip)
		if hits.last=="body" and int(chip.w)==23 and a.gun().mags[0]==n-1:passed.pistol=true
		press(g,KEY_F1)
		s.aim=false
		# An AI shot with a target behind the parked vehicle must stop at the vehicle.
		var pos=Vector2(h.point.x,h.point.z)
		a.dir=a.p.direction_to(pos)
		var z=target_at(s,0,pos+a.dir*3.)
		a.cooldown=0.
		a.spread=0.
		var prior=hits.count[0]
		s.shoot(a,0)
		print("FIELD NPC ",hits.last," count ",prior,"->",hits.count[0]," target hp ",z.hp)
		if hits.count[0]==prior+1 and hits.last in ["body","car_glass"] and z.hp==100:passed.npc=true
		z.hp=0
		a.p=old
		a.dir=old_dir

func check_scene(g):
	for car in g.crowd.parked:
		if not car.node.is_visible_in_tree():continue
		for y in [.48,1.,1.22,1.55,.72]:
			for z in [0.,.54,-.54,1.,-1.]:
				var pt=car.node.to_global(Vector3(0.,y,z))
				for kind in ["body","car_glass"]:check_point(g,pt,kind)
	for f in g.fixture_damage.sockets:
		if g.fixture_damage.available(f):check_point(g,g.fixture_damage.locate(f),"lamp")
	for face in g.facades.faces:
		if not face.get("apex"):continue
		for bay in face.bays:
			for y in [1.3,1.85,2.1,5.6]:
				for u in [.315,-.315,0.,.7]:
					check_point(g,bay.at+face.t*u+Vector3.UP*y,"pane")
