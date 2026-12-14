extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var f=g.facades.faces[a.facade_ids[1]]
	var b=f.bays[6]
	var pose=a.to_global(Vector3(0,0,9.65))
	g.tank.transform=Transform3D(a.global_basis,pose)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(53)
	check("lamps",a.fixtures.size()==34)
	check("wind",a.breeze_materials.size()==2)
	check("animated",a.sheets.emitted>=1)
	print("VIEW ",g.view_panel.values," ",root.size)
	await snap(tag+"_play")
	var saved=g.camera.global_transform
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.global_position=a.to_global(Vector3(.95,6.42,6.42))
	g.camera.look_at(a.to_global(Vector3(0,5.37,2.05)))
	await ticks(6)
	await snap(tag+"_window")
	await ticks(42)
	await snap(tag+"_wave")
	var c=b.at+Vector3.UP*1.56+f.t*.37
	g.camera.global_position=c-f.n*7.5+f.t*2.35+Vector3.UP*3.
	g.camera.look_at(c)
	for mode in ["off","pendant","day","night"]:
		a.shop_lights(mode in ["day","night"],mode!="off")
		g._set_night(mode=="night")
		await ticks(7)
		await snap(tag+"_"+mode)
	g._set_night(false)
	g.camera.global_position=a.to_global(Vector3(1.,8.,12.))
	g.camera.look_at(a.to_global(Vector3(0.,3.,1.94)))
	await ticks(14)
	await snap(tag+"_whole")
	g.camera.global_position=a.to_global(Vector3(1.75,2.55,7.15))
	g.camera.look_at(a.to_global(Vector3(.15,.47,3.14)))
	await ticks(122)
	check("landed",a.sheets.fallen[0]!=null)
	await snap(tag+"_rest")
	var group=g.bits.items.filter(func(v):return v.has("page"))
	var count0=group.size()
	var at=a.to_global(Vector3(.2,2.,4.05))
	g.bits.gust(g,at)
	print("GUST ",count0,g.bits.last_gust," ",g.bits.active.size())
	check("affected",g.bits.last_gust.get("Sheet",0)>0)
	for i in 17:
		g.bits.step(1./60.,g)
		await physics_frame
	await ticks(4)
	var highest=0.
	for item in group:highest=maxf(highest,item.at.y)
	check("raised",highest>.24,highest)
	await snap(tag+"_gust")
	check("group_moved",a.sheets.mm.get_instance_transform(3).origin.distance_to(group[3].pose.origin)>.05)
	check("landed_lifts",a.sheets.fallen[0] and a.sheets.fallen[0].at.y>.12)
	for i in 253:g.bits.step(1./60.,g)
	check("rest",g.bits.active.is_empty(),g.bits.active.size())
	g.bits.gust(g,at)
	check("again",g.bits.last_gust.get("Sheet",0)>0,g.bits.last_gust)
	for i in 253:g.bits.step(1./60.,g)
	g.facades.open(a.facade_ids[1],6,1.79)
	await ticks(9)
	check("lights_out",a.fixtures.filter(func(q):return q.visible and q.get_meta("slot")==2).is_empty())
	check("adjacent_on",a.fixtures.filter(func(q):return q.visible and q.get_meta("slot")==1).size()==2)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)