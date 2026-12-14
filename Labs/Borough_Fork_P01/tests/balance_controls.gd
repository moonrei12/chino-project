extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(0)
	for n in [1,6,2,3,4,5]:
		await tap(KEY_1+n-1)
		while current_scene==null: await process_frame
		g=current_scene
		await ticks(6)
		check("shortcut "+str(n),g.balance.course==20+n,g.balance.course)
		if n==4:
			key(KEY_W)
			await ticks(505)
			key(KEY_W,false)
			var f=g.balance.rigid
			check("rest on road",g.balance.tipped and f!=null and f.linear_velocity.length()<.2,[g.balance.peak_roll,f.position,f.linear_velocity])
			var p=g.tank.position
			key(KEY_S)
			key(KEY_A)
			await ticks(52)
			key(KEY_A,false)
			key(KEY_S,false)
			check("rolled drive lock",g.tank.position.distance_to(p)<.12 and g.speed==0.)
		if n==5:
			key(KEY_W)
			await ticks(290)
			key(KEY_A)
			var t=g.tank.transform
			await ticks(80)
			check("suspended tracks cannot steer",absf(g.tank.rotation.y)<.001 and t.origin.distance_to(g.tank.position)<.001,[g.tank.rotation.y,g.tank.position])
			key(KEY_A,false)
			key(KEY_W,false)
	await reset()
	check("clear on R",not g.balance.rigid and not g.balance.tipped and g.tank.collision_layer==g.TANK and g.concrete.proxy.collision_layer==512)
	for s in [-1.,1.]:
		await boot(22)
		# Explicit low-adhesion fixture, distinct from a normally wet surface.
		g.balance.patches[0][1]=.15
		if s>0.: g.balance.patches[0][0]=Rect2(0.,23.,3.1,17.)
		key(KEY_W)
		await ticks(221)
		key(KEY_W,false)
		check("yaw sign "+str(s),s*g.tank.rotation.y<-.012,[g.tank.rotation_degrees.y,g.tank.position])
	for h in [.82,1.78]:
		await boot(26)
		g.common.balance_height=h
		key(KEY_W)
		await ticks(45)
		key(KEY_W,false)
		print("COG ",h,g.balance.load_share)
		check("weight "+str(h),g.balance.load_share.x>.5 and (g.balance.load_share.x<.62 if h<1. else g.balance.load_share.x>.68))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(360)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)