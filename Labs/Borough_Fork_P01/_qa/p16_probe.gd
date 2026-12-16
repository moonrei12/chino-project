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
	for m in g.streets.intact.values()+a.materials.values():
		var row=m.shader.code.contains("#define ROW_KIND")
		if m.shader.code.contains("#define APEX_TRANSPARENT"):continue
		var original=m.shader
		var versions={}
		var asset=m.get_shader_parameter("orm")
		if asset:
			var kind=asset.resource_path.get_file().get_slice("_",0)
			m.set_shader_parameter("packed_pbr",load("res://_qa/"+kind+"_surface.res"))
		for mode in ["plain","pack","combined","linear","combo_lin"]:
			var code:String=original.code
			if not row and mode in ["plain","combined","combo_lin"]:
				code=code.left(code.find("instance uniform vec4 cover_center"))+"void fragment(){\n float y=building.y;\n float s=abs(building.x)*.5-building.z*.8660254;\n float spider=0.;\n "+code.substr(code.find("if(!FRONT_FACING)"))
			if asset and mode in ["pack","combined","combo_lin"]:
				code=code.replace("uniform sampler2D orm:","uniform sampler2D packed_pbr:")
				var uv="tile" if row else "UV"
				code=code.replace("vec3 maps=texture(orm,"+uv+").rgb;","vec4 ns=texture(packed_pbr,"+uv+"); vec2 maps=ns.ba;")
				code=code.replace("texture(relief,tile).rgb","vec3(ns.rg,1.)").replace("texture(bump_map,UV).rgb","vec3(ns.rg,1.)")
			if asset and mode in ["linear","combo_lin"]:
				code=code.replace("source_color,filter_linear_mipmap_anisotropic","source_color,filter_linear")
			var sh=Shader.new()
			sh.code=code
			versions[mode]=sh
		sets.append([m,original,versions,asset])
	for mode in ["base","plain","pack","combined","linear","combo_lin","control"]:
		for data in sets:
			data[0].shader=data[2].get(mode,data[1])
			if data[3] and mode in ["pack","combined","combo_lin"]:
				data[0].set_shader_parameter("packed_pbr",load("res://_qa/"+data[3].resource_path.get_file().get_slice("_",0)+"_surface.res"))
		for i in 55:await process_frame
		begin(tag+"_"+mode)
		for i in 135:await process_frame
		finish()
		await snap(tag+"_"+mode)
		print("TEST ",mode," ",root.size)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)