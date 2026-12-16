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
	var plane=g.roadbed.flat.mesh
	var clean=plane.material
	var sides=[]
	for n in g.get_children():
		if n is MeshInstance3D and n.material_override==clean:sides.append(n)
	var old=g.roadbed.mat
	var late=clean.duplicate()
	var s=Shader.new()
	s.code=clean.shader.code+"\n// late test\n"
	late.shader=s
	var early_mats=g.streets.intact.values()+a.materials.values()
	print("METRIC ",sides.size()," ",clean.shader.code.substr(0,60))
	for k in ["base","late","order","front","last","base2"]:
		print("PHASE ",k)
		plane.material=late if k in ["late","last"] else clean
		for n in sides:n.material_override=plane.material
		plane.material.render_priority=12 if k in ["order","last"] else 0
		for m in early_mats:
			m.render_priority=-8 if k=="front" and not m.shader.code.contains("#define APEX_TRANSPARENT") else 0
		for i in 44:await process_frame
		begin(tag+"_"+k)
		for i in 108:await process_frame
		finish()
		await snap(tag+"_"+k)
		print("RESULT ",k," ",root.size)
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)

