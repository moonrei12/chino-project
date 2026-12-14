extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(48)
	var a=g.get_node("Apex")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.visible=false
	for child in g.get_children():
		if child is CanvasLayer:child.visible=false
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var views=[
	["front",Vector3(0,20.,31.),Vector3(0,7.,-3.),31.],
	["detail",Vector3(-2.8,7.4,13.),Vector3(0,6.35,1.),39.],
	["sky",Vector3(8,27,10),Vector3(0,9.9,-6.),41.],
	["shop",Vector3(3.7,2.5,7.),Vector3(0,2.52,1.),47.],
	["upper",Vector3(8,13.8,6.1),Vector3(2.7,10.6,-1.),41.]]
	for v in views:
		g.camera.fov=v[3]
		g.camera.global_position=a.to_global(v[1])
		g.camera.look_at(a.to_global(v[2]))
		await ticks(6)
		await snap(tag+"_"+v[0])
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
