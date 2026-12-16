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
	var sets=[]
	var cache={}
	for m in g.streets.intact.values()+a.materials.values():
		var row=m.shader.code.contains("#define ROW_KIND")
		var params=["finish_map","relief","orm"] if row else ["stone","bump_map","orm"]
		if not m.get_shader_parameter("orm"):continue
		for p in params:
			var src=m.get_shader_parameter(p)
			if not cache.has(src):
				var im=src.get_image()
				print("MAP ",src.resource_path," ",im.get_size()," ",im.has_mipmaps())
				if im.is_compressed():im.decompress()
				im.generate_mipmaps(p in ["relief","bump_map"])
				cache[src]=ImageTexture.create_from_image(im)
			sets.append([m,p,src,cache[src]])
	for mode in ["base","normal","albedo","all","control"]:
		for data in sets:
			var use=(mode=="all" or (mode=="albedo" and data[1] in ["finish_map","stone"]) or (mode=="normal" and data[1] not in ["finish_map","stone"]))
			data[0].set_shader_parameter(data[1],data[3] if use else data[2])
		for i in 50:await process_frame
		begin(tag+"_"+mode)
		for i in 155:await process_frame
		finish()
		await snap(tag+"_"+mode)
		print("TEST ",mode," ",root.size)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)