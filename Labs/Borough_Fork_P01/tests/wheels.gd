extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",7)
	var prev=[]
	var reference=[]
	var peak=[]
	var csv=FileAccess.open("res://_qa/wheels.csv",FileAccess.WRITE)
	csv.store_line("gain,tick,left_front,left_middle,left_rear,right_front,right_middle,right_rear,heave,travel_z")
	for gain in [1.,1.5]:
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		check("default",g.wheel_travel_gain==1.5)
		g.wheel_travel_gain=gain
		await ticks(6)
		var nodes=g.wheels.filter(func(w):return w[3])
		check("wheel count",nodes.size()==16 and nodes[0][2].x<0 and nodes[8][2].x>0,nodes.size())
		place(g.tank.position,0,10.)
		key(KEY_W)
		var high=0.
		var low=0.
		var worst=0.
		var side_diff=0.
		var axle_diff=0.
		var drift=0.
		var fixed=0.
		var end=0.
		var peaks=PackedFloat32Array()
		peaks.resize(16)
		for i in 208:
			await physics_frame
			var ys=[]
			for w in nodes:
				var v=w[0].position.y-w[2].y
				peaks[ys.size()]=maxf(peaks[ys.size()],absf(v))
				ys.append(v)
				high=maxf(high,v)
				low=minf(low,v)
				if i>200: end=maxf(end,absf(v))
			for w in g.wheels:
				if not w[3]: fixed=maxf(fixed,w[0].position.distance_to(w[2]))
			for n in 8:
				side_diff=maxf(side_diff,absf(ys[n]-ys[n+8]))
			axle_diff=maxf(axle_diff,absf(ys[0]-ys[7]))
			csv.store_csv_line(PackedStringArray([gain,i,ys[0],ys[3],ys[7],ys[8],ys[11],ys[15],g.tank_mesh.position.y,g.tank.position.z]))
			if gain==1.:
				prev.append(ys)
				reference.append(Vector3(g.tank.position.z,g.tank_mesh.position.y,g.tank_mesh.rotation.x))
			else:
				for n in 16: worst=maxf(worst,absf(ys[n]-prev[i][n]*1.5))
				drift=maxf(drift,reference[i].distance_to(Vector3(g.tank.position.z,g.tank_mesh.position.y,g.tank_mesh.rotation.x)))
		key(KEY_W,false)
		print("gain ",gain," min ",low," max ",high," left/right ",side_diff," front/rear ",axle_diff," ends ",end," peaks ",peaks)
		check("independent",side_diff>.03 and axle_diff>.03 and Array(peaks).min()>.01 and fixed==0. and end<.002,[fixed,end])
		if gain>1.: check("exact gain",worst<.00001 and drift<.00001,[worst,drift])
		peak.append(high-low)
		g.reset_motion()
		check("rest",nodes.all(func(w):return w[0].position==w[2]))
	csv.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
