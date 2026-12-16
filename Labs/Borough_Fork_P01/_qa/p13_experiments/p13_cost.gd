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
	var flat=StandardMaterial3D.new()
	flat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var parts={}
	for m in g.find_children("*","GeometryInstance3D",true,false):
		if not m is MeshInstance3D and not m is MultiMeshInstance3D:continue
		var group="other"
		if a.is_ancestor_of(m):group="apex"
		elif g.roadbed.is_ancestor_of(m):group="road"
		elif m.material_override in g.streets.intact.values():group="rows"
		elif g.tank.is_ancestor_of(m):group="vehicle"
		parts.get_or_add(group,[]).append([m,m.material_override])
	for key in parts:print("COUNT ",key," ",parts[key].size())
	for k in ["base","road","apex","rows","vehicle","other","base2"]:
		print("PHASE ",k)
		for key in parts:
			for row in parts[key]:
				if is_instance_valid(row[0]):row[0].material_override=flat if k==key else row[1]
		for i in 40:await process_frame
		begin(tag+"_"+k)
		for i in 105:await process_frame
		finish()
		print("RESULT ",k," ",root.size)
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)

