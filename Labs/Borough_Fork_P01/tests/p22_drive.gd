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

	g._set_night(true)
	await ticks(100)
	begin(tag+"_night")
	for i in 270:await process_frame
	finish()
	await super.snap(tag+"_night")
	g._set_night(false)
	await ticks(95)
