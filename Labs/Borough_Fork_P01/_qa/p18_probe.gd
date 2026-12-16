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
	var original=load("res://assets/borough/Variation.png")
	var im=original.get_image()
	if im.is_compressed():im.decompress()
	print("WEATHER ",im.get_size()," ",im.get_format()," ",im.has_mipmaps())
	im.generate_mipmaps()
	var filtered=ImageTexture.create_from_image(im)
	var sets=[]
	var road=g.roadbed.flat.mesh.material
	for m in g.streets.intact.values()+a.clean_materials.values()+[road]:
		if m.get_shader_parameter("weather")!=original:continue
		var orig=m.shader
		var trim=orig.code.contains("#define ROW_KIND 0") and not orig.code.contains("#define MARKET_METAL")
		var culled=orig
		if trim:
			culled=Shader.new()
			culled.code=orig.code.replace("render_mode cull_disabled;","render_mode cull_back;")
		sets.append([m,orig,culled,trim])
	for mode in ["base","trim","road","exterior","weather","both","repeat"]:
		for s in sets:
			var m=s[0]
			var use=mode in ["weather","both"] or (mode=="road" and m==road) or (mode=="exterior" and m!=road)
			m.shader=s[2] if mode in ["trim","both"] else s[1]
			m.set_shader_parameter("weather",filtered if use else original)
		for i in 58:await process_frame
		begin(tag+"_"+mode)
		for i in 148:await process_frame
		finish()
		var total=0.
		for row in frames:total+=row[2]
		print("GPU ",mode," ",total/frames.size())
		await snap(tag+"_"+mode)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)