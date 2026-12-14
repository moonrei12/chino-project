extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var pre="pre" in OS.get_cmdline_user_args()
	var report=FileAccess.open(out+("grip_before.csv" if pre else "grip_brake.csv"),FileAccess.WRITE)
	report.store_line("surface,tick,x,z,speed,side_speed,yaw")
	for case_id in ["dry_bank","wet_bank","wet_park","wet_brake","wet_wide","dry_stop","wet_stop","control","split"]:
		var bank=case_id in ["dry_bank","wet_bank","wet_park","wet_brake","control"]
		var halt=case_id in ["dry_stop","wet_stop"]
		await boot((26 if case_id=="dry_bank" else 21) if bank else 22)
		var a=g.balance
		if case_id=="control": a.patches[0][1]=.15
		if case_id=="dry_stop": a.patches.clear()
		if case_id in ["wet_stop","wet_wide"]: a.patches[0][0]=Rect2(-9.,1.,18.,46.)
		if halt: place(Vector3(0,0,43),0.,10.)
		a.waiting=false
		var start=g.tank.position
		var peak=0.
		var peak_side=0.
		var clip=0.
		var skid=0.
		var peak_yaw=0.
		var first=0
		var min_vel=0.
		key(KEY_W,not halt and case_id!="wet_park")
		key(KEY_SPACE,halt or case_id=="wet_park")
		var n=480 if halt else (225 if case_id=="wet_brake" or not bank else 163)
		for i in n:
			if case_id=="wet_brake" and i==106:
				key(KEY_W,false)
				key(KEY_SPACE)
			await ticks(1)
			var d=g.tank.position-start
			peak=maxf(peak,absf(d.x))
			peak_side=maxf(peak_side,absf(a.side_v))
			peak_yaw=maxf(peak_yaw,absf(g.tank.rotation_degrees.y))
			skid=maxf(skid,a.slip.x)
			min_vel=minf(min_vel,g.speed)
			if halt and absf(g.speed)<.001 and not first: first=i+1
			report.store_csv_line(PackedStringArray([case_id,i+1,d.x,d.z,g.speed,a.side_v,g.tank.rotation_degrees.y]))
			if first>0 and i>first+12: break
		key(KEY_W,false)
		key(KEY_SPACE,false)
		var delta=g.tank.position-start
		print("GRIP ",case_id," max_dx lateral_peak forward final_v yaw slip stop_tick ",[peak,peak_side,-delta.z,g.speed,peak_yaw,skid,first])
		if pre: continue
		if halt:
			check(case_id,first>110 and first<160 and absf(-delta.z-(11.26 if case_id=="dry_stop" else 12.44))<.25 and absf(min_vel)<.005 and peak<.01)
		elif case_id=="control": check("slip permitted",peak>1. and peak_side>1.)
		elif case_id in ["wet_park","wet_brake"]: check(case_id,peak<.16 and absf(g.speed)<.01 and peak_side<.35)
		else: check(case_id,peak<.05 and peak_side<.08 and peak_yaw<.1 and -delta.z>3.6)
	report.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)