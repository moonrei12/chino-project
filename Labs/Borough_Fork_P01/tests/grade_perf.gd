extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for code in [14,2,12]:
		await boot(code)
		g.crowd.toggle()
		await ticks(72)
		key(KEY_W)
		await ticks(108)
		begin("grade"+str(code)+"_on")
		var peak=0.
		var rollback=false
		var n={14:185,2:325,12:470}[code]
		for i in n:
			await physics_frame
			peak=maxf(peak,g.tank_mesh.position.y)
			rollback=rollback or g.speed<-.05
		finish()
		key(KEY_W,false)
		check("slope "+str(code),{14:peak>.8,2:peak>2.3,12:rollback}[code],[g.tank.position,peak,rollback])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(340)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)