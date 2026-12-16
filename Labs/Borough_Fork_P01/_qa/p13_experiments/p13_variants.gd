extends "res://tests/run.gd"

# Diagnostic overrides are confined to this SceneTree. Game files and user settings are unchanged.
func run():
	var tag=OS.get_cmdline_user_args()[0]
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	var at=g.tank.position
	await ticks(118)
	var e=g.env
	var sun=g.sun
	var aa=root.msaa_3d
	var quality=root.screen_space_aa
	var scale3=root.scaling_3d_scale
	var angle=sun.light_angular_distance
	var mats={}
	for material in g.streets.intact.values()+g.streets.finishes.values():
		var code=material.shader.code
		if not code.contains("uniform int kind=0;"):continue
		var opt=Shader.new()
		opt.code=code.replace("uniform int kind=0;", "const int kind=%d;" % material.get_shader_parameter("kind"))
		mats[material]=[material.shader,opt,"row"]
	var cache={}
	for material in a.materials.values():
		var code=material.shader.code
		var id=material.get_shader_parameter("surface_id")
		var key=str(id)
		if not cache.has(key):
			var s=Shader.new()
			s.code=code.replace("uniform int surface_id=0;","const int surface_id=%d;" % id).replace("uniform bool tiled=false;","const bool tiled=%s;"%str(material.get_shader_parameter("tiled")))
			cache[key]=s
		mats[material]=[material.shader,cache[key],"apex"]
	var road=g.roadbed.mat
	var road_opt=Shader.new()
	road_opt.code=road.shader.code.replace("float scar=1.-COLOR.r;","const float scar=0.;")
	mats[road]=[road.shader,road_opt,"road"]
	print("METRIC ",mats.size())
	for k in ["base","row","apex","road","all","base2","all2"]:
		print("PHASE ",k)
		for material in mats:
			var data=mats[material]
			material.shader=data[1] if k.begins_with("all") or k==data[2] else data[0]
		for i in 62:await process_frame
		var label=tag+"_"+k
		begin(label)
		for i in 145:await process_frame
		finish()
		print("RESULT ",k," ",root.size)
		await snap(label)
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)

