extends "res://tests/run.gd"
const Swarm=preload("res://scripts/fork_swarm.gd")
func run():
	var tag=OS.get_cmdline_user_args()[0]
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var sizes=[0,60,115,600]
	if tag.ends_with("b"):sizes.reverse()
	for count in sizes:
		if has_meta("recorded_keys"):remove_meta("recorded_keys")
		change_scene_to_file("res://fork.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		set_meta("recorded_keys",{})
		var apex=g.get_node("Apex")
		g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),apex.to_global(Vector3(2.3,0.,10.6)))
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		var at=g.tank.position
		if count and not Swarm.spawn(g,count):
			quit(1)
			return
		await ticks(110)
		var label=tag+"_"+str(count)
		var views=[]
		begin(label)
		for tick in 360:
			if tick%60==0:views.append(g.wave.count_in_view(g.camera) if count else 0)
			await physics_frame
		finish()
		print("RESULT ",label," frames ",frames.size()," view ",views," remaining ",g.wave.remaining if count else 0," displacement ",g.tank.position.distance_to(at)," cam ",g.view_panel.values)
		check("fixed view",g.tank.position.distance_to(at)<.03)
		check("active",g.wave.remaining==count if count else not g.crowd.enabled)
		await snap(label)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
