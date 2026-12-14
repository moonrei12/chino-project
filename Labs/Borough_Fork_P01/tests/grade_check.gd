extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	for c in [1,11,2,12]:
		await boot(c)
		g.diagnostic=true
		key(KEY_W)
		var lowest=50.
		var first=false
		var high=0.
		var tilt=0.
		var old=0.
		var jump=0.
		var stop=false
		var reverse=false
		for j in 600:
			await ticks(1)
			var y=g.tank_mesh.position.y
			var a=rad_to_deg(g.tank_mesh.rotation.x)
			high=maxf(high,y)
			jump=maxf(jump,absf(y-old))
			old=y
			tilt=maxf(tilt,a)
			lowest=minf(lowest,g.tank.position.z)
			reverse=reverse or g.speed<-.05
			if j%30==0 or (g.terrain.blocked and not stop):
				print("COURSE ",c," ",j," z h angle grade v kN hit ",[snappedf(g.tank.position.z,.01),snappedf(y,.01),snappedf(a,.1),snappedf(rad_to_deg(g.terrain.grade),.1),snappedf(g.speed,.01),int(g.terrain.last_force/1000),g.terrain.blocked])
			stop=stop or g.terrain.blocked
			if not first and (g.terrain.blocked or a>(4. if c==1 else 15.)):
				await snap("up"+str(c))
				first=true
			if g.tank.position.z<10. or (stop and j>185): break
		key(KEY_W,false)
		print("SUMMARY ",c," min_z height angle max_dy stop roll ",[lowest,high,tilt,jump,stop,reverse])
		check("course "+str(c), ((lowest<10. and high>.4 and not stop) if c in [1,2] else ((stop and lowest>35.9 and high<.08) if c==11 else (lowest>24. and reverse))) and jump<.16)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
