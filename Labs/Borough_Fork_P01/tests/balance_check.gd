extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	for code in [21,26,22,23,24,25]:
		await boot(code)
		g.diagnostic=true
		var a=g.balance
		var start=g.tank.position
		var peak=0.
		var belly=0.
		var yaw=0.
		var slip=0.
		var flag=false
		var prev_y=g.tank_mesh.position.y
		var jump=0.
		var left=0.
		var min_y=INF
		key(KEY_W)
		for j in 385:
			await ticks(1)
			var p=g.tank.position
			peak=maxf(peak,absf(a.side_v))
			slip=maxf(slip,a.slip.x)
			belly=maxf(belly,a.belly)
			yaw=maxf(yaw,absf(g.tank.rotation_degrees.y))
			jump=maxf(jump,absf(g.tank_mesh.position.y-prev_y))
			prev_y=g.tank_mesh.position.y
			left=maxf(left,absf(a.load_share.x-a.load_share.y))
			if a.rigid:
				min_y=minf(min_y,a.rigid.position.y)
				flag=true
			if j%45==0: print("TICK ",code," ",j," ",[p,snappedf(g.speed,.01),a.mode,snappedf(prev_y,.01),a.load_share,snappedf(a.peak_roll,.1)])
			if j==145 and code in [21,22,26]: await snap("balance"+str(code))
			if j==230 and code in [23,24,25]: await snap("balance"+str(code))
			if code in [21,22,26] and j==162: break
			if code==23 and j==310: break
		key(KEY_W,false)
		var d=g.tank.position-start
		var summary=[d,peak,yaw,belly,slip,flag,a.peak_roll,a.impact,a.air_time,a.tipped,a.rigid!=null,jump,left,min_y]
		print("RESULT ",code," ",summary)
		match code:
			21: check("wet bank holds",absf(d.x)<.05 and peak<.05 and left>.1 and d.z<-3.6)
			26: check("hold",absf(d.x)<.03 and peak<.02 and left>.1)
			22: check("wet split holds",slip<.01 and yaw<.1 and d.z<-3.6)
			23: check("land",flag and a.impact>1. and not a.rigid and not a.tipped and jump<.24)
			24: check("roll",flag and a.peak_roll>72. and a.tipped and jump<.24)
			25: check("belly",belly>.8 and absf(g.speed)<.05 and not flag and d.z<-3.)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(340)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
