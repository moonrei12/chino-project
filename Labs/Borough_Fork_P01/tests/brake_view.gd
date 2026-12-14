extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	print(Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(40)
	var results=[]
	for n in [7,8]:
		await shortcut(KEY_1+n-1)
		check("level course "+str(n),g.balance.course==20+n and not g.inspect_side)
		await shortcut(KEY_B)
		check("trial",g.brake_trial and g.brake_start_speed==36. and g.brake_recording)
		begin("brake"+str(n)+"_on")
		await ticks(152)
		finish()
		check("settled",not g.brake_trial and not g.brake_recording and g.speed==0. and absf(g.brake_distance-(42.-g.tank.position.z))<.001,[g.brake_distance,g.brake_elapsed])
		results.append(g.brake_distance)
		await ticks(12)
		await snap("stop"+str(n))
		key(KEY_W)
		await ticks(100)
		key(KEY_W,false)
		key(KEY_SPACE)
		await ticks(85)
		key(KEY_SPACE,false)
		check("manual brake",g.speed==0. and g.brake_start_speed>5. and g.brake_start_speed<15. and g.brake_distance>.2,[g.brake_start_speed,g.brake_distance])
	check("wet/dry",results[0]-results[1]>1.,results)
	await shortcut(KEY_R)
	check("reset",g.balance.course==0 and not g.brake_trial)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func shortcut(k):
	await tap(k)
	while current_scene==null: await process_frame
	g=current_scene
	await ticks(9)
