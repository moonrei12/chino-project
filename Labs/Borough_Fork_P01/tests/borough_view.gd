extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(72)
	await snap(tag+"_start")
	var sites=[]
	var stall
	for n in g.get_children():
		if n.name.begins_with("Market"):stall=n
		if n.has_meta("screen_wall") and n.name!="Apex":sites.append(n)
	print("sites ",sites.size()," ",stall," ",g.view_panel.values)
	if not stall:
		for n in sites:print(n.name," ",n.position)
		quit(1)
		return
	for item in [[g.EAST,27.5,"market"],[g.WEST,16.,"shop"]]:
		g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(item[0])),g.point(0,-item[1],item[0]))
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(52)
		await snap(tag+"_"+item[2])
		if item[2]=="market":
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
			for i in 2:
				begin(tag+"_"+str(i))
				await ticks(150)
				finish()
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shop=sites[0]
	for n in sites:
		if n.position.distance_to(g.point(-12.,-25.,g.WEST)) < shop.position.distance_to(g.point(-12.,-25.,g.WEST)):shop=n
	for v in [["iron",stall,Vector3(6.,7.5,15.),Vector3(0.,4.,0.),40.],["canopy",stall,Vector3(-8.,21.,14.),Vector3(0.,5.,-2.),37.],["row",shop,Vector3(7.,11.,18.),Vector3(-1.,6.,-.8),42.],["shopfront",shop,Vector3(-4.,4.,10.),Vector3(0.,2.6,.15),38.]]:
		g.camera.fov=v[4]
		g.camera.global_position=v[1].to_global(v[2])
		g.camera.look_at(v[1].to_global(v[3]))
		await ticks(8)
		await snap(tag+"_"+v[0])
	g.camera.fov=34.
	g.camera.global_position=g.point(0.,6.)+Vector3.UP*57.+g.point(0.,1.)
	g.camera.look_at(g.point(0.,6.))
	await ticks(6)
	await snap(tag+"_junction")
	for n in [stall,shop]:
		var sec
		for s in g.cover.groups:
			if s.root==n:sec=s
		g.tank.global_transform=Transform3D(n.global_basis,n.to_global(Vector3(0.,0.,6.)))
		g.camera.global_position=n.to_global(Vector3(0.,12.,-12.))
		for k in 38:g.cover.step(g,1./60.)
		check("cover on",sec.mix>.98 and sec.parts.all(func(o):return o.node.material_override.shader.code.contains("cover_center")),sec.mix)
		g.camera.global_position=n.to_global(Vector3(0.,12.,22.))
		for k in 90:g.cover.step(g,1./60.)
		check("cover restore",sec.mix<.01 and sec.parts.all(func(o):return not o.node.material_override.shader.code.contains("cover_center")),sec.mix)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
