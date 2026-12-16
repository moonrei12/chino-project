extends "res://tests/p14_clock.gd"

# Capture the normal junction, then stress the same camera and drive route
# with permanently damaged streets. Use the game's normal facade entry points.
func snap(label):
	await super.snap(label)
	if not label.ends_with("_repeat"):return
	var tag=label.trim_suffix("_repeat")
	var apex=g.get_node("Apex")
	var ids=apex.facade_ids.duplicate()
	var nearby=[]
	for node in g.get_children():
		if node.get_script()==preload("res://scripts/row_frontage.gd"):
			nearby.append(node)
	nearby.sort_custom(func(a,b):return a.global_position.distance_squared_to(g.tank.position)<b.global_position.distance_squared_to(g.tank.position))
	for i in 4:ids.append(nearby[i].face_id)
	print("FACADES ",ids)
	seed(1919)
	for id in ids:
		var f=g.facades.faces[id]
		for idx in f.bays.size():
			var b=f.bays[idx]
			if idx%4==2:continue
			g.facades.open(id,idx,1.75 if idx%3==0 else 3.)
			if idx%4==0:f.apex.shock_window(f,idx,true)
		await physics_frame
	await ticks(210)
	var count=0
	for id in ids:
		var f=g.facades.faces[id]
		for bay in f.bays:
			if bay.depth>0.:count+=1
	print("BAYS ",count," groups ",g.cover.groups.size())
	check("damage",count>=26 and count==g.facades.cut_count)
	begin(tag+"_damage")
	for i in 320:await process_frame
	finish()
	await super.snap(tag+"_damage")
	var groups={"heaps":[],"sides":[],"lintels":[],"glass":[],"exposed":[]}
	var tris={}
	var original={}
	var reduced={}
	var temporary={}
	for n in g.find_children("*","MeshInstance3D",true,false):
		if not n.is_visible_in_tree():continue
		var k=""
		if n.name.begins_with("ShopDebris_"):k="heaps"
		elif n.name=="FracturedReturn":k="sides"
		elif n.name=="LintelAndCore":k="lintels"
		elif n.name.ends_with("_Glaze") or n.name.ends_with("_Clear"):k="glass"
		elif n.material_override is ShaderMaterial and (n.material_override.shader.code.contains("shop_state") or n.material_override.shader.code.contains("breached")):k="exposed"
		if k=="":continue
		groups[k].append(n)
		tris[k]=tris.get(k,0)+n.mesh.surface_get_array_index_len(0)/3
		if k in ["heaps","sides","lintels"]:
			var m=n.material_override
			original[n]=m
			if not temporary.has(m):
				var mat=m.duplicate()
				var shader=Shader.new()
				var code=m.shader.code.replace("render_mode cull_disabled;","render_mode cull_back;")
				if k!="heaps":
					code=code.substr(0,code.find("if(curve_depth>"))+code.substr(code.find("p=(MODEL_MATRIX"))
				shader.code=code
				mat.shader=shader
				temporary[m]=mat
			if n.get_instance_shader_parameter("curve_depth")==null or n.get_instance_shader_parameter("curve_depth")==0.:
				reduced[n]=temporary[m]
	print("TEST TRIS ",tris)
	for mode in ["control","sides","heaps","lintels","glass","static","thin","base","static","thin","control2"]:
		var items=groups.get(mode,[])
		for obj in items:obj.hide()
		if mode in ["static","thin"]:
			for obj in reduced:
				if mode=="static" and obj in groups.heaps:continue
				obj.material_override=reduced[obj]
		for i in 35:await process_frame
		begin(tag+"_"+mode)
		for i in 127:await process_frame
		finish()
		var values=Vector3.ZERO
		for r in frames:values+=Vector3(r[1],r[2],r[4])
		print("GPU ",mode," ",items.size()," ",values/frames.size())
		if mode in ["control","static","thin","base"]:await super.snap(phase)
		for obj in items:obj.show()
		for obj in original:obj.material_override=original[obj]
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
	await create_timer(4.).timeout
