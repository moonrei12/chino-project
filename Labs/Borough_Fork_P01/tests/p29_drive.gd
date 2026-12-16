extends "res://tests/p22_drive.gd"

func run():
	if "contact_review" not in OS.get_cmdline_user_args():
		await super.run()
		return
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var car=g.crowd.parked[1]
	await ticks(155)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	begin(tag+"_still")
	await ticks(330)
	finish()
	var n=car.node
	var s=g.surface_hits
	var gl=n.get_node("Wren_Glass")
	var shell=n.get_node("Wren_Body")
	check("batch",car.profile.parts.size()==2 and gl.get_blend_shape_count()==16 and shell.get_blend_shape_count()==16)
	check("lenses",g.fixture_damage.by_kind.get("vehicle_lens")==12)
	print("POS ",n.global_position," ",g.tank.global_position," ",g.camera.unproject_position(n.global_position)," ",g.view_panel.values)
	await snap(tag+"_start")
	var game=g.camera
	var eye=Camera3D.new()
	g.add_child(eye)
	eye.position=n.to_global(Vector3(4.9,3.12,-5.85))
	eye.look_at(n.to_global(Vector3(0,.79,0)))
	eye.fov=28.
	eye.current=true
	await ticks(14)
	await snap(tag+"_detail")
	shell.set_instance_shader_parameter("failed_lenses",3)
	await ticks(10)
	await snap(tag+"_off")
	shell.set_instance_shader_parameter("failed_lenses",0)
	g._set_night(true)
	await ticks(25)
	await snap(tag+"_night")
	g._set_night(false)
	eye.position=n.to_global(Vector3(-3.22,2.84,6.94))
	eye.look_at(n.to_global(Vector3(0,.83,.34)))
	await ticks(14)
	await snap(tag+"_rear")
	shell.set_instance_shader_parameter("failed_lenses",12)
	await ticks(10)
	await snap(tag+"_rear_off")
	shell.set_instance_shader_parameter("failed_lenses",0)
	for j in [-1,1]:
		eye.position=n.to_global(Vector3(j*7.3,2.22,.56))
		eye.look_at(n.to_global(Vector3(0,.83,0)))
		await ticks(14)
		await snap(tag+("_left" if j<0 else "_right"))
	var pane=s.vehicle_hit(car,n.to_global(Vector3(2.,1.25,.5)),n.to_global(Vector3(.06,1.25,.5)))
	var door=s.vehicle_hit(car,n.to_global(Vector3(2.,.71,.5)),n.to_global(Vector3(.06,.71,.5)))
	check("glass",pane.get("type")=="car_glass",pane.get("type"))
	check("door",door.get("type")=="body",door.get("type"))
	game.current=true
	eye.queue_free()
	await ticks(25)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)