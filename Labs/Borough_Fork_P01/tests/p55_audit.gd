extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(70)
	var totals={}
	var seen={}
	for o in g.find_children("*","GeometryInstance3D",true,false):
		if not o.is_visible_in_tree():continue
		var shape=o.multimesh.mesh if o is MultiMeshInstance3D and o.multimesh else (o.mesh if o is MeshInstance3D else null)
		if not shape:continue
		var rootnode=o
		while rootnode.get_parent()!=g:rootnode=rootnode.get_parent()
		var label=str(rootnode.name).get_slice("@",0)
		if rootnode.get_script()==preload("res://scripts/row_frontage.gd"):label="rows"
		elif rootnode.is_in_group("street_props"):label="vehicles"
		elif o.material_override==g.roadbed.flat.mesh.material:label="paving"
		var box=o.global_transform*o.get_aabb()
		var visible=true
		for plane in g.camera.get_frustum():
			if plane.distance_to(box.get_center())>plane.normal.abs().dot(box.size*.5):
				visible=false
				break
		var m=o.material_override
		var k=totals.get_or_add(label,[0,0,0,{},{}])
		k[0]+=1
		if visible:k[1]+=1
		k[2]+=shape.get_surface_count()
		k[3][shape.get_instance_id()]=1
		k[4][m.get_instance_id() if m else -1]=1
		if label in ["Apex","PublicRealm","paving"] or (label=="rows" and not seen.has(o.name)):
			seen[o.name]=true
			print("ITEM ",label," ",o.name," ",shape.get_class()," ",shape.get_surface_count()," mat ",m.get_instance_id() if m else -1," faces ",shape.surface_get_array_len(0) if shape is ArrayMesh else 0," mm ",o.multimesh.instance_count if o is MultiMeshInstance3D else 0," shadow ",o.cast_shadow," visi ",visible)
	for k in totals:
		var v=totals[k]
		print("TOTAL ",k," ",v.slice(0,3)," shapes ",v[3].size()," finishes ",v[4].size())
	current_scene.queue_free()
	await process_frame
	await process_frame
	quit()
