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
	for obj in apex.find_children("*","MeshInstance3D",true,false):
		if not obj.is_visible_in_tree():continue
		var box=obj.mesh.get_aabb()
		print("PIECE ",obj.name," ",snappedf(box.position.y,.01)," ",snappedf(box.end.y,.01)," ",obj.mesh.get_faces().size()/3)
	for obj in nearby[0].panels:
		if not obj is MeshInstance3D:continue
		var box=obj.mesh.get_aabb()
		print("ROW ",obj.name," ",snappedf(box.position.y,.01)," ",snappedf(box.end.y,.01))

var last_sections=[]
var last_draw=-1
func on_post():
	var delta=Time.get_ticks_usec()-post
	super.on_post()
	if not recording or not phase_now.ends_with("_drive"):return
	var sections=[]
	for group in g.cover.groups:
		if group.mix>0.:sections.append(str(group.root.name,"@",group.root.position.snapped(Vector3.ONE)))
	var calls=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	if calls!=last_draw or sections!=last_sections or delta>22000:
		print("TRACE ",frames.size()," frame ",delta," pos ",g.tank.position," mix ",sections," draw ",calls," mesh ",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)," surface ",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))
		last_sections=sections
		last_draw=calls
