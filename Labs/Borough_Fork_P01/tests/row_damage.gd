extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	var keys={}
	set_meta("recorded_keys",keys)
	g.mouse_active=false
	await ticks(55)
	var shop
	var hall=g.get_node("Market")
	var target=g.point(-(g.WIDTHS.x+3.35),27.)
	var count=0
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		count+=1
		if shop==null or n.position.distance_to(target)<shop.position.distance_to(target):shop=n
	check("registered",count==32 and g.facades.faces.size()==35,[count,g.facades.faces.size(),g.facades.cells.size()])
	var blazing=[]
	var lit=0
	var blackout=0
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		if n.blaze:blazing.append(n)
		elif n.power:lit+=1
		else:blackout+=1
	check("power mix",lit>0 and blackout>0 and blazing.size()==2,[lit,blackout,blazing.size()])
	var id=shop.face_id
	var f=g.facades.faces[id]
	var bay=f.bays[2]
	var bit=1<<int(bay.slot)
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),bay.at-f.n*(g.common.half_size().y+.115))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(14)
	check("start",g._clear(g.tank,g.hull_col,g.tank.transform))
	keys[KEY_W]=true
	for i in 105:
		await physics_frame
		if shop.cracked:break
	check("first crack",shop.cracked&bit and shop.shattered==0 and shop.mask==0,shop.cracked)
	await ticks(24)
	check("glass first",shop.shattered&bit and shop.mask==0,shop.shattered)
	var stop_frames=0
	var travelled=0.
	var prev_pose=g.tank.position
	for j in 222:
		await physics_frame
		travelled+=prev_pose.distance_to(g.tank.position)
		prev_pose=g.tank.position
		if shop.mask!=0 and g.measured<.01:stop_frames+=1
		else:stop_frames=0
		if stop_frames>=26:
			print("stopped after ",j+1," ticks, travelled ",travelled)
			break
	check("stationary",stop_frames>=26,stop_frames)
	keys.clear()
	check("pressure",shop.mask&bit and bay.depth>.74 and bay.depth<1.11 and absf(g.measured)<.02,[shop.mask,bay.depth,g.measured])
	check("solid",g._clear(g.tank,g.hull_col,g.tank.transform))
	var prev=g.tank.position
	keys[KEY_S]=true
	await ticks(153)
	keys.clear()
	check("exit",prev.distance_to(g.tank.position)>2.,prev.distance_to(g.tank.position))
	await snap(tag+"_drive")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	g.tank.position=g.point(0.,12.)
	g.tank.reset_physics_interpolation()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for obj in [shop,hall]:
		var label="hall" if obj.hall else "row"
		var face=g.facades.faces[obj.face_id]
		var index=2
		var b=face.bays[index]
		var pos=b.at+face.n*b.depth+Vector3.UP*1.72
		var v=Vector3(4.7,7.1,14.) if obj.hall else Vector3(4.,6.3,13.)
		g.camera.global_position=obj.to_global(v)
		g.camera.look_at(obj.to_global(Vector3(0,3.66,0.)))
		g.camera.fov=41.
		for k in 92:g.cover.step(g,1./60.)
		await ticks(6)
		await snap(tag+"_"+label+"_before")
		var hits=g.facades.burst({"point":pos,"dir":face.n,"wall":{"collider":b.body}})
		await ticks(10)
		check(label+" burst",hits>=1 and b.art!=null and obj.upper_broken&(1<<b.slot),[obj.mask,hits,obj.upper_broken])
		await snap(tag+"_"+label+"_dust")
		await ticks(107)
		check(label+" pile",obj.debris.piles.has(b.slot) and obj.debris.piles.size()>=1,obj.debris.piles.size())
		if obj.hall:
			var pier=face.bays[0]
			g.facades.burst({"point":pier.at+Vector3.UP*1.2,"dir":face.n,"wall":{"collider":pier.body}})
			await ticks(111)
			check("pillar",pier.depth>1.8 and obj.debris.piles.has(pier.slot),pier.depth)
			check("light off",obj.lights.any(func(l):return not l.visible))
		await snap(tag+"_"+label+"_damaged")
		var prior=obj.mask
		var camera=g.camera.global_transform
		var pos0=g.tank.global_transform
		g.tank.global_transform=Transform3D(obj.global_basis,obj.to_global(Vector3(0,0,6)))
		g.camera.global_position=obj.to_global(Vector3(0,12,-12))
		for k in 38:g.cover.step(g,1./60.)
		await ticks(3)
		check("covered",obj.panels.all(func(o):return o.material_override.shader.code.contains("cover_center")))
		g.camera.global_transform=camera
		g.tank.global_transform=pos0
		g.tank.reset_physics_interpolation()
		for k in 80:g.cover.step(g,1./60.)
		await ticks(5)
		check("solid_again",obj.panels.all(func(o):return not o.material_override.shader.code.contains("cover_center")))
		check("persistent",obj.mask==prior and obj.panels.all(func(o):return int(o.get_instance_shader_parameter("shop_state").x)==prior))
		await snap(tag+"_"+label+"_returned")
		g.facades.open(obj.face_id,index,4.1)
		await ticks(3)
		var ray=g.flights.ray(b.at-face.n*.13+Vector3.UP*1.2,b.at+face.n*4.+Vector3.UP*1.2)
		check("3m core",is_equal_approx(b.depth,3.) and ray and ray.collider.get_meta("catalog","")=="BuildingCore",[b.depth,ray.get("position")])
	check("central isolated",g.get_node("Apex").mask==0)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
