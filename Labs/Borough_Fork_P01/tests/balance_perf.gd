extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for code in [21,23,24,25]:
		await boot(code)
		g.crowd.toggle()
		await ticks(72)
		key(KEY_W)
		if code!=21: await ticks(122)
		begin("balance"+str(code)+"_on")
		var n={21:163,23:221,24:375,25:188}[code]
		var peak=0.
		for i in n:
			await physics_frame
			peak=maxf(peak,absf(g.balance.side_v))
		finish()
		key(KEY_W,false)
		var a=g.balance
		check("balance "+str(code),{21:peak<.05 and g.tank.position.z<33.9,23:a.impact>1. and not a.rigid,24:a.tipped,25:a.belly>.8}[code],[peak,a.impact,a.peak_roll,g.tank.position,a.belly])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(310)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)