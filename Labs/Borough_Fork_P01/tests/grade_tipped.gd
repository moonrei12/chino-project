extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(14)
	var b=g.concrete.blocks[0]
	
	await ticks(220)
	print("POSE ",b.body.transform,b.body.sleeping)
	for pt in b.body.feet.slice(0,6): print("VERT ",b.body.transform*pt)
	place(Vector3(0,0,b.body.position.z+5.),0.,3.6)
	key(KEY_W)
	var peak=0.
	for i in 210:
		await ticks(1)
		if i%25==0: print("TIP RUN ",[i,g.tank.position.z,g.tank_mesh.position.y,g.terrain.grade,g.speed,b.body.position])
		peak=maxf(peak,g.tank_mesh.position.y)
		if g.tank.position.z<b.body.position.z-4.: break
	key(KEY_W,false)
	check("ride tipped concrete",peak>.72 and not b.broken and g.tank.position.z<20.2 and absf(b.body.position.z-24.)<.25,[peak,b.body.position,g.tank.position,g.terrain.riding.size()])
	await ticks(20)
	check("proxy restored",g.terrain.riding.is_empty() and g.concrete.proxy.get_collision_exceptions().is_empty())
	place(Vector3(0,0,18.9),PI,3.)
	key(KEY_W)
	await ticks(65)
	key(KEY_W,false)
	check("high side pushes",b.body.position.z>24.5 and g.terrain.riding.is_empty(),b.body.position)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(330)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)