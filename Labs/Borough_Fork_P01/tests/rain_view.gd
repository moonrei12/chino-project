extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	print(Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(60)
	check("level",g.balance.course==27 and not g.inspect_side and absf(g.terrain.plane.z)<.00001)
	for obj in g.crowd.parked:
		if obj.origin.z>20. and absf(obj.origin.x)<8.: print("parked ",obj.origin)
	await snap("rain_level")
	key(KEY_W)
	await ticks(39)
	begin("rainflat_on")
	await ticks(204)
	key(KEY_W,false)
	var pos=g.tank.position
	var v=g.speed
	await ticks(189)
	finish()
	check("release and settle",g.speed==0. and absf(g.tank.position.x)<.001 and is_equal_approx(g.balance.grip.x,g.common.wet_grip),[v,pos,g.tank.position,g.speed,g.balance.grip])
	await snap("rain_stop")
	for n in [1,6,7]:
		await tap(KEY_1+n-1)
		while current_scene==null: await process_frame
		g=current_scene
		await ticks(10)
		check("shortcut",g.balance.course==20+n and not g.inspect_side,n)
		if n==7: break
		key(KEY_W)
		await ticks(143)
		if n==1: await snap("rain_ramp")
		await ticks(83)
		if n==1: await snap("rain_exit")
		await ticks(76)
		key(KEY_W,false)
		check("no drop",g.balance.peak_roll==0. and not g.balance.rigid and absf(g.tank.rotation_degrees.y)<1.,g.tank.position)
		print("end ",n," ",g.tank.position," ",g.tank.rotation_degrees," ",g.balance.peak_roll)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(400)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
