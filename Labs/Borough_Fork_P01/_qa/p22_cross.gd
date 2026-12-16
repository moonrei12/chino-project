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
	var walls=[]
	var all=[]
	var basic=apex.ready_lining[0].get_node("LintelAndCore").material_override
	for n in g.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.material_override==g.get_meta("solid_return"):walls.append(n)
		if n.has_meta("settled"):all.append(n)
	var solid=g.get_meta("solid_return")
	print("TEST groups ",walls.size()," ",all.size())
	var data=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	for mode in [0,1,2,3,3,2,1,0,1,3,0,2]:
		for n in walls:n.material_override=solid if mode&1 else basic
		for n in all:
			var i=0
			for src in apex.debris.shapes:
				if src==n.mesh or src.has_meta("rest_mesh") and src.get_meta("rest_mesh")==n.mesh:break
				i+=1
			var on=mode&2 and n.get_meta("depth")>=3.
			n.extra_cull_margin=.05 if mode&2 else 2.4
			var shape=apex.debris.shapes[i]
			n.mesh=shape.get_meta("rest_mesh") if on else shape
			n.material_override=apex.debris.settled if on else apex.debris.material
		for i in 22:await process_frame
		begin(tag+"_"+str(mode))
		for i in 108:await process_frame
		finish()
		var total=Vector3.ZERO
		for row in frames:total+=Vector3(row[1],row[2],row[4])
		data[mode]+=total/frames.size()/3.
		print("GPU ",mode," ",total/frames.size())
	print("GPU RESULTS ",data)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
	await create_timer(4.).timeout
