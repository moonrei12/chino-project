extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var pre="pre" in OS.get_cmdline_user_args()
	var f=FileAccess.open(out+("rain_pre.csv" if pre else "rain_brake.csv"),FileAccess.WRITE)
	f.store_line("trial,tick,x,z,v,side,yaw,bank,grade,left,right,slip,mode")
	for trial in ["cross","dry_cross","up","down","park_up","park_down","coast","coast_dry","brake","brake_dry","turn","turn_dry","curve_brake","split_brake","reverse"]:
		var bank=trial in ["cross","dry_cross","up","down","park_up","park_down"]
		await boot((26 if trial=="dry_cross" else 21) if bank else 22)
		var a=g.balance
		var reverse=trial=="reverse"
		if not bank:
			if trial.ends_with("dry"): a.patches.clear()
			elif trial!="split_brake": a.patches[0][0]=Rect2(-12.,-15.,24.,62.)
			place(Vector3(0,0,30 if reverse else 43),0.,-4. if reverse else 10.)
		var origin=g.tank.position
		var max_lat=0.
		var fell=false
		var max_slip=0.
		var early_slip=0.
		var end_grade_speed=0.
		var safe_yaw=0.
		var stop=0
		var coast=trial.begins_with("coast") or reverse
		var steer=trial.begins_with("turn") or trial=="curve_brake"
		key(KEY_W,bank or steer)
		key(KEY_SPACE,not (bank or coast or steer))
		for i in (480 if coast else 290):
			if bank and i==52:
				key(KEY_A,trial.ends_with("down"))
				key(KEY_D,trial.ends_with("up"))
			if bank and i==98:
				key(KEY_A,false)
				key(KEY_D,false)
				if trial.begins_with("park"):
					key(KEY_W,false)
					key(KEY_SPACE)
			if steer and i==1: key(KEY_A)
			if steer and i==56:
				key(KEY_A,false)
				key(KEY_W,false)
				key(KEY_SPACE,trial=="curve_brake")
			await ticks(1)
			var p=g.tank.position-origin
			max_lat=maxf(max_lat,absf(a.side_v))
			max_slip=maxf(max_slip,maxf(a.slip.x,a.slip.y))
			if i<154:
				early_slip=maxf(early_slip,max_slip)
				end_grade_speed=g.speed
				safe_yaw=g.tank.rotation_degrees.y
			fell=fell or a.rigid!=null
			if i>0 and not bank and absf(g.speed)<.001 and stop==0: stop=i+1
			f.store_csv_line(PackedStringArray([trial,i+1,p.x,p.z,g.speed,a.side_v,g.tank.rotation_degrees.y,g.terrain.plane.z,g.terrain.grade,a.load_share.x,a.load_share.y,maxf(a.slip.x,a.slip.y),a.mode]))
			if stop>0 and i>stop+10: break
		var delta=g.tank.position-origin
		print("RAIN ",trial," dx,dz,peak_side,peak_slip,yaw,end_speed,stop,slip154,v154,yaw154 ",[delta.x,delta.z,snappedf(max_lat,.001),snappedf(max_slip,.001),snappedf(g.tank.rotation_degrees.y,.01),snappedf(g.speed,.001),stop,early_slip,end_grade_speed,safe_yaw])
		if not pre:
			if trial in ["cross","dry_cross"]:
				check(trial,not fell and absf(delta.x)<.15 and absf(g.tank.rotation_degrees.y)<1. and -delta.z>15. and max_lat<.15)
			if trial.begins_with("coast"):
				check(trial,stop>190 and stop<250 and -delta.z>16. and -delta.z<20. and max_lat<.001)
			if trial in ["brake","brake_dry","split_brake"]:
				var target={"brake":12.44,"brake_dry":11.26,"split_brake":11.82}[trial]
				check(trial,stop>110 and stop<160 and absf(-delta.z-target)<.25 and max_lat<.001)
			if trial=="reverse": check(trial,delta.z>2.5 and delta.z<3.7 and stop>0)
			if trial=="down": check("downhill",early_slip<.01 and end_grade_speed>4. and end_grade_speed<5.1)
			if trial.begins_with("park"): check(trial,absf(g.speed)<.001 and max_lat<.001)
		for k in [KEY_W,KEY_A,KEY_D,KEY_SPACE]: key(k,false)
	f.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
