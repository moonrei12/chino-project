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
	g._set_night(true)
	await ticks(96)
	var marks=apex.get_node("Escape")
	var old=Shader.new()
	old.code="#define FLAT_TERRAIN\n"+preload("res://scripts/p23_control.gdshader").code
	var flat=g.roadbed.flat.mesh
	var current=flat.material
	var before=current.duplicate()
	before.shader=old
	for item in old.get_shader_uniform_list():
		if current.get_shader_parameter(item.name)!=null:before.set_shader_parameter(item.name,current.get_shader_parameter(item.name))
	var data=[Vector3.ZERO,Vector3.ZERO]
	var step_id=0
	for mode in [0,1,1,0,1,0,0,1]:
		flat.material=before if mode==0 else current
		marks.show_marks(mode==1)
		for i in 42:await process_frame
		begin(tag+"_"+str(step_id)+"_"+str(mode))
		for i in 153:await process_frame
		finish()
		var total=Vector3.ZERO
		for row in frames:total+=Vector3(row[1],row[2],row[4])
		data[mode]+=total/frames.size()/4.
		print("GPU ",mode," ",total/frames.size())
		if step_id<2:await super.snap(tag+"_ref"+str(mode))
		step_id+=1
	print("GPU RESULTS ",data)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
	await create_timer(4.).timeout
