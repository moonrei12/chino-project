extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	var keys={}
	set_meta("recorded_keys",keys)
	g.mouse_active=false
	await ticks(150)
	check("spawn",g.roadbed.events==3 and g._clear(g.tank,g.hull_col,g.tank.transform))
	await snap("street_start")
	keys[KEY_W]=true
	var a=g.get_node("Apex")
	var crack=-1
	var glass=-1
	var open=-1
	for tick in 185:
		await physics_frame
		if a.cracked!=0 and crack<0:crack=tick
		if a.shattered!=0 and glass<0:glass=tick
		if a.mask!=0 and open<0:open=tick
	check("glass",crack>=0 and glass>crack and open>glass and open-glass>=24,[crack,glass,open])
	check("open",g.get_node("Apex").mask==28 and g._clear(g.tank,g.hull_col,g.tank.transform))
	keys.clear()
	keys[KEY_S]=true
	await ticks(150)
	keys.clear()
	await snap("street_exit")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for node in g.get_children():
		if node is CanvasLayer:node.hide()
	var face=g.facades.faces[a.facade_ids[1]]
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var c=face.bays[4].at+Vector3.UP*1.72-face.t*1.08
	g.camera.position=c-face.n*5.7+face.t*2.8+Vector3.UP*1.3
	g.camera.look_at(c)
	await ticks(8)
	await snap("street_column")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
