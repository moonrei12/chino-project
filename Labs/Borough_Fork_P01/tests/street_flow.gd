extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(true)
	g.supply.enabled=true
	g.supply.rng.seed=3337
	await ticks(12)
	var fixed=g.camera.basis
	var sight=g.wave.count_in_view(g.camera)
	check("front",sight>=600,[sight,rad_to_deg(asin(fixed.z.y))])
	await snap("street_start")
	await tap(KEY_C)
	await tap(KEY_V)
	begin("street_drive_rush")
	key(KEY_W)
	await ticks(262)
	finish()
	check("both outcomes",g.flights.pressed>0 and g.flights.tossed>0,[g.flights.pressed,g.flights.tossed])
	await snap("street_contact")
	await ticks(108)
	key(KEY_W,false)
	check("yaw and speed lock",g.camera.basis.is_equal_approx(fixed),g.camera.basis)
	await boot(true)
	g.supply.enabled=true
	g.supply.rng.seed=522
	await ticks(12)
	var w=g.wave
	g.crowd.alive.fill(false)
	w.down.fill(2.)
	w.remaining=0
	for i in w.TOTAL:w.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
	await ticks(2)
	var low=1000
	var top=0
	begin("street_supply_on")
	for t in 336:
		if t%80==60:
			var drop=0
			for i in w.TOTAL:
				if w.down[i]>0. or not g.camera.is_position_in_frustum(w.pos[i]+Vector3.UP):continue
				g.flights.launch(w,i,Vector3.RIGHT,3.,0.,true)
				drop+=1
				if drop==55:break
		await ticks(1)
		var n=w.count_in_view(g.camera)
		low=mini(low,n)
		top=maxi(top,n)
		
	finish()
	await snap("street_supply")
	check("continuous",low>=30 and g.supply.supplied>160,[low,top,g.supply.supplied])
	check("pool count",w.remaining==w.down.count(0.),[w.remaining,w.down.count(0.)])
	var guard=true
	for f in g.flights.flying:
		if f.skin_id>=115 and w.down[f.skin_id-115]==0.:guard=false
	check("skin id",guard)
	await tap(KEY_T)
	check("toggle",not g.supply.enabled)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)