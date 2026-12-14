extends "res://tests/run.gd"
# Timed mixed-load cycles. Measure gameplay only; report reload duration separately.
func run():
	var args=OS.get_cmdline_user_args()
	var count=int(args[1]) if args.size()>1 else 2
	out+=args[0]+"_"
	set_meta("recorded_keys",{})
	set_meta("breakthrough",true)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	g=current_scene
	await ticks(40)
	for pass_no in count:
		if pass_no:
			var before=Time.get_ticks_msec()
			await tap(KEY_H)
			while current_scene==null: await process_frame
			g=current_scene
			print("reload ms ",Time.get_ticks_msec()-before)
			await ticks(25)
		var name="loop%02d"%pass_no
		begin(name)
		await ticks(90)
		key(KEY_W)
		await ticks(395)
		key(KEY_W,false)
		check(name+" crowd",g.wave.remaining<550,g.wave.remaining)
		place(Vector3(9.48,0,-4.6)+Basis(Vector3.UP,.32).z*9,.32,10)
		key(KEY_W)
		await ticks(125)
		key(KEY_W,false)
		check(name+" bus",g.blocked_impacts>0 and g.measured<.001,g.blocked_impacts)
		await tap(KEY_N)
		place(Vector3(-1,0,-21),-PI/2,10)
		key(KEY_W)
		await ticks(110)
		key(KEY_W,false)
		check(name+" wall",g.wall_count>=3 and g.tank.position.x<10.05,g.wall_count)
		place(Vector3(-7,0,20),PI)
		await tap(KEY_F)
		key(KEY_A)
		await ticks(100)
		key(KEY_A,false)
		check(name+" indoor",g.on_foot and g.roof.cast_shadow==3)
		key(KEY_D)
		await ticks(100)
		key(KEY_D,false)
		await tap(KEY_F)
		await tap(KEY_N)
		await ticks(60)
		check(name+" return",not g.on_foot and not g.night and g.fragments.is_empty() and g.pool.size()==72)
		finish()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
