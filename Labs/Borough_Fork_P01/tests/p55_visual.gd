extends "res://tests/run.gd"
# Compare every static box and pavement vertex in submission order, and all six colliders.
func collect():
	var boxes=[]
	var pavement=[]
	var limits=[]
	var walks=[]
	for node in g.plaza.get_children():
		if not node is MultiMeshInstance3D or not node.multimesh.mesh is BoxMesh:continue
		var mm=node.multimesh
		for i in mm.instance_count:
			boxes.append([node.global_transform*mm.get_instance_transform(i),mm.get_instance_color(i),node.layers,node.cast_shadow])
	for node in g.get_children():
		if node.has_meta("map_edge"):
			limits.append([node.global_transform,node.collision_layer,node.collision_mask,node.get_child(0).shape.size])
		elif node.has_meta("walkway"):
			walks.append([node.global_transform,node.collision_layer,node.collision_mask,node.get_child(0).shape.points])
		elif node is MeshInstance3D and node.material_override==g.roadbed.flat.mesh.material:
			var a=node.mesh.surface_get_arrays(0)
			var indices=a[Mesh.ARRAY_INDEX]
			print("pavement vertices ",a[Mesh.ARRAY_VERTEX].size())
			if indices==null:indices=range(a[Mesh.ARRAY_VERTEX].size())
			for j in indices:
				pavement.append([node.global_transform*a[Mesh.ARRAY_VERTEX][j],a[Mesh.ARRAY_NORMAL][j],node.layers,node.cast_shadow])
	check("counts",boxes.size()==318 and pavement.size()==306 and limits.size()==3 and walks.size()==3,[boxes.size(),pavement.size(),limits.size(),walks.size()])
	return {"boxes":boxes,"pavement":pavement,"limits":limits,"walkways":walks,"tile_keys":g.roadbed.key_for_slot,"tile_slots":g.roadbed.slot_for_key}

func run():
	set_meta("recorded_keys",{})
	var tag=OS.get_cmdline_user_args()[0]
	var prior="before" in tag
	change_scene_to_file("res://_qa/p55_prior/fork.tscn" if prior else "res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(105)
	print("camera ",g.view_panel.values)
	var data=collect()
	var path=out+"p55_baseline.bin"
	if prior:
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_var(data)
		file.close()
	else:
		var file=FileAccess.open(path,FileAccess.READ)
		var expected=file.get_var()
		file.close()
		for k in data:check(k,data[k]==expected[k],data[k].size())
	if not headless:
		await snap(tag+"_day")
		g._set_night(true)
		await ticks(58)
		await snap(tag+"_night")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
