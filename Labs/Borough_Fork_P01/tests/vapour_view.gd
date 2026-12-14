extends "res://tests/run.gd"
func run():
	var args=OS.get_cmdline_user_args()
	var tag=args[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	var keys={}
	set_meta("recorded_keys",keys)
	g.mouse_active=false
	var v=g.vapour
	print("VIEW ",g.view_panel.values," ",root.size)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await ticks(84)
	var idle=v.intensity
	check("idle",v.live>=12 and v.last_side.min()>6,[v.live,v.last_side,idle])
	await snap(tag+"_idle")
	if "measure" in args:
		for i in 4:
			v.enabled=i==1 or i==2
			await ticks(80)
			begin(tag+("_on_" if v.enabled else "_off_")+str(i))
			await ticks(120)
			finish()
		v.enabled=true
		await ticks(67)
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.current=true
	cam.fov=36.
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	frame_rear(cam)
	await ticks(6)
	await snap(tag+"_rear")
	var start=g.tank.global_position
	keys[KEY_W]=true
	for i in 83:
		await physics_frame
		frame_rear(cam)
		if i==45:await snap(tag+"_push")
	var moved=start.distance_to(g.tank.global_position)
	check("moving",v.intensity>idle+.16 and moved>.4,[v.live,v.intensity,moved,g.motors.revs])
	await snap(tag+"_moving")
	g.camera.current=true
	for n in g.get_children():
		if n is CanvasLayer:n.show()
	await ticks(16)
	await snap(tag+"_drive")
	keys[KEY_A]=true
	await ticks(44)
	await snap(tag+"_turn")
	var live=v.live
	var worst=0.
	for i in 2:
		var closest=999.
		for j in v.live:
			closest=minf(closest,v.pos[j].distance_to(g.tank_mesh.to_global(v.OUTLETS[i])))
		worst=maxf(worst,closest)
	check("emitter_tracks",worst<.83 and live<=v.LIMIT,[worst,live])
	keys.clear()
	keys[KEY_SPACE]=true
	await ticks(146)
	keys.clear()
	await ticks(65)
	check("calm",v.intensity<.1,[v.intensity,v.live])
	g.life.disabled=true
	await ticks(110)
	check("stopped",v.live==0,v.live)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
func frame_rear(cam):
	var t=g.tank_mesh.global_transform
	cam.global_position=t*Vector3(1.97,3.32,6.81)
	cam.look_at(t*Vector3(0.,1.91,3.))
