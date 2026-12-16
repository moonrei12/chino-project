extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(1)
	# Parameter sweep on the same surface, without art. Compare from both ends.
	var s=g.terrain.surfaces[0]
	print("LIMITS ",g.terrain.front," ",g.terrain.rear," new ",g.terrain.climb_limit(true)," ",g.terrain.climb_limit(false))
	for h in [.46,.65,.90,1.04]:
		for rev in [false,true]:
			s.height=h
			var code=KEY_S if rev else KEY_W
			place(Vector3(0,0,37.5),PI if rev else 0.,-3.9 if rev else 9.8)
			key(code)
			var min_z=INF
			var blocked=false
			var drift=0.
			var last=37.
			var peak=0.
			for j in 205:
				await ticks(1)
				peak=maxf(peak,g.tank_mesh.position.y)
				min_z=minf(min_z,g.tank.position.z)
				blocked=blocked or g.terrain.blocked
				if j>140: drift=maxf(drift,absf(g.tank.position.z-last))
				last=g.tank.position.z
				if last<24.: break
			key(code,false)
			var passable=h<(.77 if rev else .98)
			check("step %.2f rev=%s"%[h,rev],(min_z<24. and not blocked) if passable else (min_z>35.94 and blocked and drift<.0001),[min_z,peak,drift,blocked])
			if not passable:
				var out_key=KEY_W if rev else KEY_S
				key(out_key)
				await ticks(80)
				key(out_key,false)
				check("escape",g.tank.position.z>min_z+.45,g.tank.position.z)
	await boot(1)
	place(Vector3(2.37,0,39),0.,2.)
	key(KEY_W)
	var roll=0.
	var angular=0.
	var previous=0.
	for j in 300:
		await ticks(1)
		roll=maxf(roll,absf(rad_to_deg(g.tank_mesh.rotation.z)))
		angular=maxf(angular,absf(rad_to_deg(g.tank_mesh.rotation.x)-previous))
		previous=rad_to_deg(g.tank_mesh.rotation.x)
		if g.tank.position.z<23.: break
	key(KEY_W,false)
	check("single track",roll>4. and g.tank.position.z<23. and angular<1.6,[roll,angular,g.tank.position.z])
	await boot(2)
	place(Vector3(0,0,29.8))
	key(KEY_SPACE)
	await ticks(72)
	var held=g.tank.position.z
	check("hill hold",absf(held-29.8)<.001 and absf(g.speed)<.001,[held,g.speed])
	key(KEY_SPACE,false)
	await ticks(44)
	check("rollback",g.speed<-.5 and g.tank.position.z>held+.25,[g.speed,g.tank.position.z])
	var slab=g.terrain.surfaces[0]
	for test in [[20.,.6,50000.,1],[20.,.20,50000.,-1],[28.,.6,50000.,1],[31.,.6,50000.,-1],[33.,.6,50000.,-1],[20.,.6,90000.,-1]]:
		slab.height=tan(deg_to_rad(test[0]))*slab.run
		g.common.track_grip=test[1]
		g.inertia.mass_kg=test[2]
		place(Vector3(0,0,29.8))
		g.inertia.drive_force=g.common.climb_force
		key(KEY_W)
		await ticks(36)
		key(KEY_W,false)
		check("start "+str(test),g.speed*test[3]>(.001 if test[0]==31. else .025) and absf(rad_to_deg(g.terrain.grade)-test[0])<.25,[g.speed,rad_to_deg(g.terrain.grade),g.terrain.slipping])
	await boot(0)
	place(Vector3(-5.1,0,-24),0.,2.)
	key(KEY_W)
	var peak=0.
	for j in 290:
		await ticks(1)
		peak=maxf(peak,g.tank_mesh.position.y)
		if g.tank.position.z<-42.: break
	key(KEY_W,false)
	check("normal roadworks",peak>.35 and g.tank.position.z<-42.,[peak,g.tank.position])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
