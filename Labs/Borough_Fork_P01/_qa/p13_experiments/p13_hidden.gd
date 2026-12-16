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
	var rows=[]
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd") or n.hall or n.bevel!=0.:continue
		var occ=OccluderInstance3D.new()
		var box=BoxOccluder3D.new()
		box.size=Vector3(n.frontage_width-.8,6.8,5.5)
		occ.occluder=box
		occ.position=Vector3(0,4.2,-6.4)
		n.add_child(occ)
		rows.append(occ)
	var plane=g.roadbed.flat.mesh
	var clean=plane.material
	var sides=[]
	for n in g.get_children():
		if n is MeshInstance3D and n.material_override==clean:sides.append(n)
	var old=g.roadbed.mat
	print("METRIC ",rows.size()," ",sides.size()," ",plane.material==old)
	var mats={}
	for material in g.streets.intact.values()+a.materials.values():
		var code=material.shader.code
		if not "cull_disabled" in code or "APEX_TRANSPARENT" in code:continue
		var opt=Shader.new()
		opt.code=code.replace("cull_disabled","cull_back")
		mats[material]=[material.shader,opt]
	for k in ["normal","oldroad","occ","back","normal2"]:
		print("PHASE ",k)
		root.use_occlusion_culling=k=="occ"
		plane.material=old if k=="oldroad" else clean
		for n in sides:n.material_override=plane.material
		for m in mats:m.shader=mats[m][1 if k=="back" else 0]
		for i in 65:await process_frame
		begin(tag+"_"+k)
		for i in 128:await process_frame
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

