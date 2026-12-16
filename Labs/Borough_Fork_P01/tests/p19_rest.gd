extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(58)
	var a=g.get_node("Apex")
	var pieces=g.concrete.pieces
	var manager=pieces.resting
	var id=a.facade_ids[1]
	var f=g.facades.faces[id]
	var bay=f.bays[5]
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	g.facades.open(id,5,1.2)
	await ticks(5)
	var dust=bay.art.get_node("Dust")
	check("dust_started",dust.visible)
	var roof=a.find_children("Roof_Slate*","MeshInstance3D",true,false)[0]
	check("roof_fast",roof.material_override==a.clean_materials.Slate)
	await ticks(227)
	check("dust_done",not dust.visible)
	check("sleep_batch",manager.batches.size()==1,manager.batches.size())
	if manager.batches.is_empty():
		quit(1)
		return
	var batch=manager.batches.values()[0]
	var node=batch.node
	var original_count=0
	var difference=0.
	var normal_diff=0.
	var tint_diff=0.
	var mesh=node.mesh
	var combined=0
	var exact=true
	for piece in batch.items:
		original_count+=piece.get_child(0).mesh.get_faces().size()
		exact=exact and piece.sleeping and not piece.get_child(0).visible and not piece.freeze and not piece.get_child(1).disabled
	for surface in mesh.get_surface_count():
		var arrays=mesh.surface_get_arrays(surface)
		var n=0
		for piece in batch.items:
			if piece.get_child(0).material_override!=mesh.surface_get_material(surface):continue
			var src=piece.get_child(0).mesh.surface_get_arrays(0)
			for k in src[Mesh.ARRAY_VERTEX].size():
				var p=piece.to_global(src[Mesh.ARRAY_VERTEX][k])
				var q=node.to_global(arrays[Mesh.ARRAY_VERTEX][n])
				difference=maxf(difference,p.distance_to(q))
				var normal=piece.global_basis*src[Mesh.ARRAY_NORMAL][k]
				normal_diff=maxf(normal_diff,normal.distance_to(arrays[Mesh.ARRAY_NORMAL][n]))
				var diff=src[Mesh.ARRAY_COLOR][k]-arrays[Mesh.ARRAY_COLOR][n]
				tint_diff=maxf(tint_diff,max(absf(diff.r),absf(diff.g),absf(diff.b)))
				n+=1
		combined+=n
	check("same_mesh",exact and original_count==combined and combined==mesh.get_faces().size() and difference<.00001 and normal_diff<.0003 and tint_diff<.004,[batch.items.size(),original_count,combined,difference,normal_diff,tint_diff])
	await snap(tag+"_batched")
	node.hide()
	for piece in batch.items:piece.get_child(0).show()
	await ticks(6)
	await snap(tag+"_unbatched")
	node.show()
	for piece in batch.items:piece.get_child(0).hide()
	var first=batch.items[0]
	var old_pos=first.position
	first.apply_central_impulse(Vector3.UP*first.mass*2.6)
	await ticks(5)
	check("wake",not first.sleeping and first.get_child(0).visible and first.position.distance_to(old_pos)>.025 and not manager.batches.has(first.batch),first.position.distance_to(old_pos))
	await ticks(172)
	var old_batch=first.batch
	check("settle_again",manager.batches.has(old_batch))
	pieces.cursor=pieces.pool.find(first)
	g.facades.open(id,5,2.8)
	check("pool_reuse",not manager.batches.has(old_batch) and first.batch!=old_batch and first.get_child(0).visible)
	await ticks(6)
	check("dust_again",dust.visible)
	for i in 8:
		g.facades.open(a.facade_ids[2],i,2.7)
		await ticks(2)
	await ticks(238)
	var members={}
	var ok=true
	for key in manager.batches:
		for obj in manager.batches[key].items:
			ok=ok and obj.batch==key and not members.has(obj) and obj.sleeping
			members[obj]=true
	for obj in pieces.pool:
		ok=ok and obj.get_child(0).visible!=members.has(obj)
	check("wrap",ok and members.size()>30 and manager.get_child_count()==manager.batches.size(),[manager.batches.size(),members.size(),manager.get_child_count()])
	check("dust_again_done",not dust.visible)
	var row=next_shop()
	var row_face=g.facades.faces[row.face_id]
	row.shock_window(row_face,1,false)
	var promoted=0
	var same_clip=true
	for panel in row.panels:
		if panel.name.ends_with("_Detail"):
			if panel.material_override==g.streets.finishes.Detail:promoted+=1
		elif panel.name.ends_with("_Slate") or panel.name.ends_with("_Trim"):
			check("upper_only_"+str(panel.name),panel.has_meta("damage_finish"))
		if panel.has_meta("damage_finish"):
			same_clip=same_clip and g.cover.variant(panel.material_override)==g.cover.variant(panel.get_meta("damage_finish"))
	check("upper_only",promoted>0 and same_clip)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func next_shop():
	for n in g.get_children():
		if n.get_script()==preload("res://scripts/row_frontage.gd") and not n.hall and n.modules==1:return n
	return null
