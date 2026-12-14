extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	print("GPU ",RenderingServer.get_video_adapter_name()," ",root.size)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for n in [30,35,32,33,34,31]:
		await boot(n)
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var p=g.crowd.parked[0]
		place(Vector3(0,0,28),0.,7.)
		var eye=Camera3D.new()
		g.add_child(eye)
		eye.position=Vector3(6.9,4.9,20.5)
		eye.look_at(Vector3(0,1.,17.5))
		eye.fov=58.
		eye.current=true
		await ticks(2)
		await snap("fleet_model"+str(n))
		key(KEY_W)
		await ticks(59)
		await snap("fleet_contact"+str(n))
		await ticks(15)
		await snap("fleet_fold"+str(n))
		await ticks(23)
		await snap("fleet_pass"+str(n))
		key(KEY_W,false)
	await boot(30)
	g.diagnostic=true
	g.crowd.toggle()
	await ticks(60)
	await snap("fleet_start")
	key(KEY_W)
	begin("fleet_on")
	await ticks(342)
	finish()
	key(KEY_W,false)
	await snap("fleet_driven")
	for n in [31,32,30,33,34]:
		await boot(n)
		g.diagnostic=true
		place(Vector3(0,0,25))
		var p=g.crowd.parked[0]
		var event={"vehicle":p,"point":p.origin+Vector3.UP,"dir":Vector3.FORWARD}
		g.blast.apply(g,event)
		if not p.destroyed: g.blast.apply(g,event)
		await ticks(18)
		if n in [30,33]: await snap("fleet_flash"+str(n))
		await ticks(94)
		print("KICK ",n," ",[p.bursts,p.scatter,g.coaches[0].slides])
		if n in [30,33]: await snap("fleet_wreck"+str(n))
		check("one burst",p.bursts==1 and p.destroyed and p.scatter>0.)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(370)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
