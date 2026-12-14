extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	g.set_physics_process(false)
	g.hud.get_parent().visible=false
	place(Vector3(0,0,72))
	g.turret.rotation.y=0.
	var view=g.camera
	var joint=g.tip_node.get_parent()
	print("RENDER ",g.tank_mesh.global_transform," ",g.turret.transform," ",joint.transform)
	for mesh in joint.get_children():
		if mesh is MeshInstance3D:print("MESH ",mesh.name," ",mesh.transform," ",mesh.get_aabb())
	for n in g.tip_node.get_children():
		print("ANCHOR ",n.name," ",n.transform)
	var focus=joint.global_position
	view.position=focus+Vector3(0,0,-6.)
	view.look_at(focus)
	view.fov=17.
	view.reset_physics_interpolation()
	await ticks(6)
	await snap("model_front")
	view.position=focus+Vector3(3.2,1.85,-4.)
	view.look_at(focus)
	view.fov=21.
	view.reset_physics_interpolation()
	await ticks(6)
	await snap("model_right")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	quit()
