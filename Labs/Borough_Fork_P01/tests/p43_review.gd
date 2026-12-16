extends "res://tests/p14_clock.gd"
func run():
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(90)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," camera ",g.view_panel.values," scale ",root.scaling_3d_scale)
	var truck
	for c in g.coaches:
		if c.p.node.get_meta("crush_type")=="truck" and (not truck or c.p.origin.distance_to(g.tank.position)<truck.p.origin.distance_to(g.tank.position)):truck=c
	var mat=truck.p.node.get_node("Shell").material_override
	var factor=mat.get_shader_parameter("white_coat_scale")
	var tint=mat.get_shader_parameter("white_map_tint")
	check("reflectance",is_equal_approx(factor,.5),factor)
	check("white tint",is_equal_approx(tint.r,.98),tint)
	var terrain=g.terrain
	var bonus=minf(.22,.19*g.load_ratio)
	print("REACH ",terrain.front+bonus," -> ",terrain.climb_limit(true,bonus)," back ",terrain.rear+bonus," -> ",terrain.climb_limit(false,bonus))
	for c in g.coaches:
		var p=c.p
		if p.node.get_meta("crush_type")!="suv":continue
		var gap=Vector3(5.,0.,-p.length*.79)
		var h=Vector3.LEFT
		check("previous corner",not p.profile.entry(gap,h,terrain.front+bonus,g.load_ratio),p.profile.entry_height)
		check("new corner",p.profile.entry(gap,h,terrain.climb_limit(true,bonus),g.load_ratio),p.profile.entry_height)
		check("door push",not p.profile.entry(Vector3(5.,0.,0.),h,terrain.climb_limit(true,bonus),g.load_ratio))
		break
	if not headless:
		for old in [true,false]:
			mat.set_shader_parameter("white_coat_scale",1. if old else factor)
			await ticks(28)
			await snap("p43_before" if old else "p43_after")
			var center=g.camera.unproject_position(truck.p.node.to_global(Vector3(0.,3.13,.84)))
			print("ROOF ",center)
			var img=root.get_texture().get_image()
			var energy=0.
			var white_pixels=0
			for y in range(-40,40):
				for x in range(-25,25):
					var pixel=img.get_pixelv(Vector2i(center)+Vector2i(x,y))
					energy+=pixel.get_luminance()
					if pixel.get_luminance()>.98:white_pixels+=1
			print("ROOF mean ",energy/4000.," clipped ",white_pixels)
		var start=g.tank.transform
		g.tank.position=g.point(-3.6,27.8)
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		for old in [true,false]:
			mat.set_shader_parameter("white_coat_scale",1. if old else factor)
			await ticks(35)
			await snap("p43_glare_old" if old else "p43_glare_new")
			print("GLARE ",g.camera.unproject_position(truck.p.node.to_global(Vector3(0.,3.13,.84))))
		g.tank.transform=start
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(45)
		begin("p43_street")
		key(KEY_W)
		for i in 325:await physics_frame
		key(KEY_W,false)
		key(KEY_SPACE)
		finish()
		await snap("p43_street")
		await ticks(75)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
