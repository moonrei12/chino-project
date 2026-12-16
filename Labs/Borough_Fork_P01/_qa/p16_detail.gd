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
	var modes=["base","trim","pbr","neat","both","control"]
	for m in g.streets.intact.values()+a.materials.values():
		var row=m.shader.code.contains("#define ROW_KIND")
		if m.shader.code.contains("#define APEX_TRANSPARENT"):continue
		var original=m.shader
		var versions={}
		var asset=m.get_shader_parameter("orm")
		var is_trim=original.code.contains("#define ROW_KIND 0")
		for mode in modes:
			var code:String=original.code
			if not row and mode in ["neat","both"]:
				code=code.left(code.find("instance uniform vec4 cover_center"))+"void fragment(){\n float y=building.y;\n float s=abs(building.x)*.5-building.z*.8660254;\n float spider=0.;\n "+code.substr(code.find("if(!FRONT_FACING)"))
			if asset and (mode in ["pbr","both"] or (mode=="trim" and is_trim)):
				code=code.replace("hint_normal,filter_linear_mipmap_anisotropic","hint_normal,filter_linear_mipmap").replace("orm:filter_linear_mipmap_anisotropic","orm:filter_linear_mipmap")
			if row and mode in ["neat","both"] and is_trim:
				code=code.replace("if(kind==0 && UV.x>79.)","if(false)")
			if code==original.code:
				versions[mode]=original
				continue
			var sh=Shader.new()
			sh.code=code
			versions[mode]=sh
		sets.append([m,versions])
	for mode in modes:
		for data in sets:data[0].shader=data[1][mode]
		for i in 75:await process_frame
		begin(tag+"_"+mode)
		for i in 155:await process_frame
		finish()
		if mode not in ["control","neat"]:await snap(tag+"_"+mode)
		print("TEST ",mode," ",root.size)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)