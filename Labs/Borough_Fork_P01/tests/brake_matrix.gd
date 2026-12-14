extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var pre="pre" in OS.get_cmdline_user_args()
	var f=FileAccess.open(out+("brake_pre.csv" if pre else "brake_post.csv"),FileAccess.WRITE)
	f.store_line("surface,start_mps,tick,distance,v,mu_left,mu_right,yaw")
	var distances={}
	for surface in ["dry","wet","split","mirror","entry","low","cement","wet_cement"]:
		var bank=surface.ends_with("cement")
		await boot((21 if surface=="wet_cement" else 26) if bank else 22)
		var b=g.balance
		if not bank:
			if surface=="dry": b.patches.clear()
			else:
				b.patches[0][0]=Rect2(-10.,-12.,20.,60.)
				if surface=="low": b.patches[0][1]=.22
				if surface=="split": b.patches[0][0]=Rect2(-10.,-12.,10.,60.)
				if surface=="mirror": b.patches[0][0]=Rect2(0.,-12.,10.,60.)
				if surface=="entry": b.patches[0][0]=Rect2(-10.,-12.,20.,49.)
		var runs=[10.,5.,-4.] if surface in ["dry","wet"] else ([5.] if bank else [10.])
		distances[surface]=[]
		for start in runs:
			if not bank: place(Vector3(0,0,30 if start<0 else 42),0.,start)
			b.waiting=false
			g.speed=start
			var origin=g.tank.position
			var prev=absf(start)
			var stop=0
			var stable=true
			var pos=Vector3.ZERO
			var path=0.
			key(KEY_SPACE)
			for i in 390:
				var from=g.tank.position
				await ticks(1)
				path+=from.distance_to(g.tank.position)
				stable=stable and g.speed*signf(start)>=-.00001 and absf(g.speed)<prev+.00001
				prev=absf(g.speed)
				f.store_csv_line(PackedStringArray([surface,start,i+1,path,g.speed,b.grip.x,b.grip.y,g.tank.rotation_degrees.y]))
				if not stop and prev<.0001:
					stop=i+1
					pos=g.tank.position
				if stop and i>=stop+13: break
			key(KEY_SPACE,false)
			var d=g.tank.position-origin
			distances[surface].append(path)
			print("STOP ",surface," ",start," ",[path,stop,d.x,g.tank.rotation_degrees.y])
			check("stationary "+surface,stable and stop>0 and pos.distance_to(g.tank.position)<.001)
			if surface in ["dry","wet"]: check("straight",absf(d.x)<.001)
			if not pre and surface in ["split","mirror"]:
				check("split sign",(1. if surface=="split" else -1.)*g.tank.rotation_degrees.y<-.1)
	if not pre:
		for i in 3:
			check("wet > dry "+str(i),distances.wet[i]>distances.dry[i]+.05)
		check("partial",distances.dry[0]<distances.entry[0] and distances.entry[0]<distances.wet[0])
		check("split",distances.dry[0]<distances.split[0] and distances.split[0]<distances.wet[0] and absf(distances.split[0]-distances.mirror[0])<.01)
		check("low grip",distances.low[0]>distances.wet[0]*1.4)
		check("bank",distances.cement[0]<distances.wet_cement[0])
	f.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
