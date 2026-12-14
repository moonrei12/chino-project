extends "res://tests/run.gd"
var rows=[]
var awnings=[]
var shapes=[]
var labels=[]
func footprint(n,points,label):
	var poly=PackedVector2Array()
	for p in points:
		var a=n.to_global(Vector3(p.x,0,p.y))
		poly.append(Vector2(a.x,a.z))
	if Geometry2D.is_polygon_clockwise(poly):poly.reverse()
	shapes.append(poly)
	labels.append(label)
func area(poly):
	var result=0.
	for j in poly.size():result+=poly[j].cross(poly[(j+1)%poly.size()])
	return absf(result)*.5
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(36)
	var corners=[]
	var smoke=[]
	var lit=[]
	var dark=[]
	var ids=0
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		rows.append(n)
		for panel in n.panels:
			if not panel.name.begins_with("Row") or not panel.name.ends_with("_Trim"):continue
			if panel.name.substr(3,1) not in ["0","2","5"]:continue
			for k in [-2,-1,1,2]:
				var points=PackedVector2Array()
				for local in [Vector2(-.92,.239),Vector2(.92,.239),Vector2(.92,1.39),Vector2(-.92,1.39)]:
					var world=panel.to_global(Vector3(k*1.996+local.x,2.7,local.y))
					points.append(Vector2(world.x,world.z))
				awnings.append([rows.size()-1,points])
		var w=n.frontage_width*.5
		var k=n.bevel
		var d=11.1 if n.hall else 10.
		var f=-1.06 if n.hall else .19
		footprint(n,[Vector2(-w,f),Vector2(w,f),Vector2(w,-3.),Vector2(w-maxf(k,0.)*7.,-d),Vector2(-w-minf(k,0.)*7.,-d),Vector2(-w,-3.)],str(n.name)+str(n.position))
		if k!=0.:corners.append(n)
		if n.blaze:smoke.append(n)
		elif n.power:lit.append(n)
		else:dark.append(n)
		ids+=g.facades.faces[n.face_id].bays.size()
	var a=g.get_node("Apex")
	var polygon=[]
	for p in a.hull:polygon.append(Vector2(p.x,p.z))
	footprint(a,polygon,"apex")
	footprint(a,[Vector2(-4,-17.64615),Vector2(4,-17.64615),Vector2(4,-29.64615),Vector2(-4,-29.64615)],"annex")
	var canopy_hits=0
	for i in awnings.size():
		var aw=awnings[i]
		for j in shapes.size():
			if aw[0]==j:continue
			for patch in Geometry2D.intersect_polygons(aw[1],shapes[j]):
				if area(patch)>.001:
					print("AWNING WALL ",i," ",j," ",area(patch))
					canopy_hits+=1
		for j in i:
			for patch in Geometry2D.intersect_polygons(aw[1],awnings[j][1]):
				if area(patch)>.001:
					print("AWNING PAIR ",i," ",j," ",area(patch))
					canopy_hits+=1
	check("awnings",canopy_hits==0 and awnings.size()>0,[canopy_hits,awnings.size()])
	var overlaps=0
	for i in shapes.size():
		for j in i:
			for v in Geometry2D.intersect_polygons(shapes[i],shapes[j]):
				if area(v)>.015:
					print("OVERLAP ",labels[i]," ",labels[j]," area ",area(v))
					overlaps+=1
	check("footprints",overlaps==0,[overlaps,shapes.size(),ids])
	check("states",corners.size()==4 and smoke.size()==2 and lit.size()>0 and dark.size()>0,[corners.size(),smoke.size(),lit.size(),dark.size()])
	if headless:
		current_scene.queue_free()
		await process_frame
		await process_frame
		OS.delay_msec(350)
		print("DONE failures=",failures)
		quit(failures)
		return
	var target=smoke[1]
	g.tank.transform=Transform3D(target.global_basis,target.to_global(Vector3(0,0,8.9)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(34)
	await snap(tag+"_play")
	g.tank.hide()
	g.set_process(false)
	g.set_physics_process(false)
	for c in g.get_children():
		if c is CanvasLayer:c.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n in [corners[0],corners[2]]:
		var edge=signf(n.bevel)*n.frontage_width*.5
		g.camera.fov=44.
		g.camera.global_position=n.to_global(Vector3(edge+signf(n.bevel)*2.2,29.,-4.6))
		g.camera.look_at(n.to_global(Vector3(edge,0.,-4.5)))
		await ticks(8)
		await snap(tag+"_roof"+str(rows.find(n)))
	for n in corners+smoke+[lit[0],dark[0],g.get_node("Market")]:
		var label=str(rows.find(n))
		print("CAM ",label," ",n.position," ",n.bevel," ",n.power," ",n.blaze," ",n.shattered)
		var edge=signf(n.bevel)*n.frontage_width*.5
		var focus=Vector3(edge,3.8 if edge!=0. else 1.8,0.)
		var offset=Vector3(-edge*.73+1.,9.3,12.) if edge!=0. else Vector3(2.,3.25,8.8)
		g.camera.fov=44.
		g.camera.global_position=n.to_global(focus+offset)
		g.camera.look_at(n.to_global(focus))
		g.tank.global_position=n.to_global(Vector3(0.,0.,7.))
		for i in 72:g.cover.step(g,1./60.)
		await ticks(6)
		await snap(tag+"_face"+label)
	for n in smoke:
		check("burning",n.flame.visible and n.hot.visible)
		g.facades.open(n.face_id,3,2.12)
		check("fire cleared",not n.flame.visible and not n.hot.visible)
	await ticks(125)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
