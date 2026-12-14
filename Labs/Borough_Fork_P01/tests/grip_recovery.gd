extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var dist=[]
	for surface in ["dry","wet","low","dry_reverse","wet_reverse"]:
		await boot(22)
		var a=g.balance
		if surface.begins_with("dry"): a.patches.clear()
		else:
			a.patches[0][0]=Rect2(-8.,5.,16.,42.)
			if surface=="low": a.patches[0][1]=.15
		place(Vector3(0,0,36))
		var way=-1. if surface.ends_with("reverse") else 1.
		a.side_v=way*2.
		key(KEY_W)
		var stop=0
		var increasing=false
		var last=2.
		for i in 143:
			await ticks(1)
			if absf(a.side_v)>last+.0001: increasing=true
			last=absf(a.side_v)
			if stop==0 and last<.0001: stop=i+1
		key(KEY_W,false)
		dist.append(absf(g.tank.position.x))
		print("DRIFT ",surface," ",[g.tank.position.x,stop,last])
		check(surface,stop>1 and last<.0001 and not increasing and g.tank.position.x*way>.2)
	check("order + mirror",dist[0]<dist[1] and dist[1]<dist[2] and absf(dist[0]-dist[3])<.001 and absf(dist[1]-dist[4])<.001,dist)
	await boot(21)
	g.balance.waiting=false
	g.balance.patches[0][1]=.15
	await ticks(24)
	var before=g.balance.side_v
	g.balance.patches[0][1]=g.common.wet_concrete_grip
	await ticks(120)
	check("regain grip",before<-.5 and absf(g.balance.side_v)<.001 and not g.balance.sliding,[before,g.balance.side_v])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(340)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)