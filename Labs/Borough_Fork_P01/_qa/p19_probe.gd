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
	var groups={"pieces":[], "heaps":[], "sides":[], "lintels":[], "dust":[]}
	for b in g.concrete.pieces.pool:
		if b.visible:groups.pieces.append(b.get_child(0))
	var asleep=0
	for b in g.concrete.pieces.pool:
		if b.sleeping:asleep+=1
	print("GROUP sleeping=",asleep)
	for n in g.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree():continue
		if n.name.begins_with("ShopDebris_"):groups.heaps.append(n)
		if n.name=="FracturedReturn":groups.sides.append(n)
		if n.name=="LintelAndCore":groups.lintels.append(n)
		if n.name=="Dust":groups.dust.append(n)
	for mode in ["control","pieces","heaps","sides","lintels","dust","all","base"]:
		var items=groups.get(mode,[])
		if mode=="all":
			for part in groups.values():items+=part
		for obj in items:obj.hide()
		for i in 32:await process_frame
		begin(tag+"_"+mode)
		for i in 118:await process_frame
		finish()
		var values=Vector3.ZERO
		for r in frames:values+=Vector3(r[1],r[2],r[4])
		print("GROUP ",mode," ",items.size()," ",values/frames.size())
		for obj in items:obj.show()
	current_scene.queue_free()
	await process_frame
	await process_frame
	quit(failures)
	await create_timer(4.).timeout
