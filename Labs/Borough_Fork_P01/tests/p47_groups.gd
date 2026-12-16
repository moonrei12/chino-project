extends "res://tests/p14_clock.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	set_meta("recorded_keys",{})
	await ticks(90)
	print("CAM ",g.view_panel.values)
	await snap(tag+"_start")
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(70)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and not g.crowd.enabled)
	await snap(tag+"_junction")
	var groups={"ground":[],"apex":[],"rows":[],"props":[]}
	for obj in g.find_children("*","GeometryInstance3D",true,false):
		if not obj.is_visible_in_tree():continue
		var branch=obj
		while branch.get_parent()!=g:branch=branch.get_parent()
		if branch==g.roadbed or obj.material_override==g.roadbed.flat.mesh.material:groups.ground.append(obj)
		elif branch==a:groups.apex.append(obj)
		elif branch.get_script() in [preload("res://scripts/row_frontage.gd"),preload("res://scripts/corner_pier.gd")]:groups.rows.append(obj)
		elif branch==g.plaza or branch.is_in_group("street_props"):groups.props.append(obj)
	for k in ["Trim","Stock","Detail","Glaze","Slate"]:
		groups[k]=[]
		for item in groups.rows:
			if ("_"+k) in String(item.name):groups[k].append(item)
		if groups[k]:
			var obj=groups[k][0]
			print("GROUP ",obj.name," ",obj.mesh.get_faces().size()/3," ",obj.mesh.get_aabb())
	for kind in groups:
		print("GROUP ",kind," ",groups[kind].size())
		if kind!="props":check(kind,not groups[kind].is_empty())
	for mode in (["full","control"] if "brief" in OS.get_cmdline_user_args() else ["full","Trim","Stock","Slate","Detail","Glaze","ground","rows","apex","props","both","control"]):
		var objects=groups.rows+groups.apex if mode=="both" else groups.get(mode,[])
		for obj in objects:obj.hide()
		for i in 38:await process_frame
		begin(tag+"_"+mode)
		for i in 100:await process_frame
		finish()
		print("TEST ",mode," ",root.size)
		for obj in objects:obj.show()
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
