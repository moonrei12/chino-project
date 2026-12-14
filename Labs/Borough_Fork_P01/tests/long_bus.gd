extends "res://tests/long_road.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	await course(KEY_G,true)
	check("long bus starts",g.tank.position.z==92 and get_meta("lab_course")==18,g.tank.position)
	var bus=g.crowd.parked.filter(func(p):return p.kind=="bus")[0]
	var coach=g.coaches[bus.actor_id]
	var last=0.
	key(KEY_W)
	for i in 730:
		await physics_frame
		if coach.events>0 or coach.slides>.04:break
		last=g.measured
	key(KEY_W,false)
	await ticks(52)
	check("long bus contact",last>9.8 and coach.slides>.04 and not bus.rule.climb,[last,coach.slides,coach.events,bus.origin,g.tank.position])
	await course(KEY_R)
	check("regular reset",absf(g.tank.position.z)<5.,g.tank.position)
	await course(KEY_H)
	check("wave restored",g.wave!=null and g.wave.remaining>600,g.tank.position)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
