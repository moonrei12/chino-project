extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var id=a.facade_ids[1]
	var f=g.facades.faces[id]
	var p=f.bays[6].at
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),p-f.n*6.6)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(52)
	print("VIEW ",g.view_panel.values,root.size)
	await snap(tag+"_play")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var u=Vector3.UP
	for v in [["door",p+u*1.89,-f.n*5.8+f.t*1.8+u*1.35],["pull",p+u*1.33,-f.n*1.92+f.t*.64+u*.34],["shop",f.bays[5].at+u*1.75,-f.n*4.6+f.t*.9+u*.86],["nose",a.to_global(Vector3(0,2.92,1.83)),a.global_basis*Vector3(1.8,2.43,8.8)],["angle",a.to_global(Vector3(0,3.23,1.04)),a.global_basis*Vector3(-2.2,6.9,12.45)],["broken",p+u*1.87,-f.n*7.+f.t*2.+u*2.6]]:
		if v[0]=="broken":
			g.facades.open(id,6,2.7)
			await ticks(80)
		g.camera.global_position=v[1]+v[2]
		g.camera.look_at(v[1])
		await ticks(6)
		await snap(tag+"_"+v[0])
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)