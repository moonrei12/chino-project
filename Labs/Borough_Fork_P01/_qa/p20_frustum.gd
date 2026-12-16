extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(90)
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(70)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and not g.crowd.enabled)
	var dir=-g.sun.global_basis.z
	var fr=g.camera.get_frustum()
	var sets={"cast":[],"lamps":[]}
	var lights=[]
	var all=[]
	for n in g.find_children("*","Light3D",true,false):
		if n==g.sun or not n.is_visible_in_tree() or not n.distance_fade_enabled:continue
		lights.append(n)
	for node in g.get_children():
		if node.get_script()!=preload("res://scripts/row_frontage.gd") and node!=a:continue
		for o in node.find_children("*","MeshInstance3D",true,false):
			if o.cast_shadow==1 and o.is_visible_in_tree():all.append(o)
	for night in [false,true]:
		if night:g._set_night(true)
		await ticks(70)
		dir=-g.sun.global_basis.z
		var inactive=[]
		var clear=[]
		var hard=[]
		var dense=[]
		for lamp in lights:
			var sphere=lamp.omni_range if lamp is OmniLight3D else lamp.spot_range
			if g.camera.global_position.distance_to(lamp.global_position)>lamp.distance_fade_begin+lamp.distance_fade_length+.75:
				inactive.append(lamp)
			elif outside(fr,lamp.global_position,sphere+1.):clear.append(lamp)
		for o in all:
			var b=o.global_transform*o.mesh.get_aabb()
			if excludes(fr,b,dir,2.):hard.append(o)
			if excludes(fr,b,dir,.3):dense.append(o)
		print("TEST ",night," outside ",hard.size()," dense ",dense.size()," / ",all.size()," lamps ",inactive.size()," ",clear.size()," / ",lights.size())
		for name in ["base","hard","dense","sleep","all","repeat"]:
			var group=hard if name in ["hard","all"] else (dense if name=="dense" else [])
			var off=inactive+clear if name in ["sleep","all"] else []
			for o in group:o.cast_shadow=0
			for o in off:o.hide()
			for i in 32:await process_frame
			begin(tag+("_night_" if night else "_day_")+name)
			for i in 115:await process_frame
			finish()
			var total=Vector3.ZERO
			for r in frames:total+=Vector3(r[1],r[2],r[4])
			print("GPU ",night," ",name," ",total/frames.size())
			if name in ["base","all","repeat"]:await snap(phase)
			for o in group:o.cast_shadow=1
			for o in off:o.show()
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func outside(fr,p,r):
	for plane in fr:
		if plane.distance_to(p)>r:return true
	return false

func excludes(fr,b,dir,margin):
	for plane in fr:
		var n=plane.normal
		var base=b.get_center()-n.sign()*b.size*.5
		if plane.distance_to(base)<=margin:continue
		if n.dot(dir)>=0.:return true
		var q=n-Vector3.UP*n.dot(dir)/dir.y
		var p=b.get_center()-q.sign()*b.size*.5
		if plane.distance_to(p+dir*((-2.-p.y)/dir.y))>margin:return true
	return false
