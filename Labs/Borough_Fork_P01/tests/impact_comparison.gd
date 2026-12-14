extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	set_meta("lab_course",4)
	set_meta("breakthrough",false)
	for spec in [[50000.,0.,0.],[50000.,0.,1.19]]:
		await boot(4)
		var b=g.concrete.blocks[0]
		var start=b.node.position
		place(Vector3(spec[2],0,30.),0.,4.)
		var file=FileAccess.open(out+"impact_"+str(spec[2])+".csv",FileAccess.WRITE)
		file.store_line("tick,controller,travel,x,z,block_travel,yaw,lean")
		key(KEY_W)
		var low=10.
		var approach=0.
		var first=0
		var tilt=0.
		for i in 230:
			if i==49: key(KEY_W,false)
			await ticks(1)
			var dist=b.node.position.distance_to(start)
			if i>=4 and i<49:
				low=minf(low,g.measured)
				if dist<.003 and b.hp==2: approach=maxf(g.measured,approach)
				elif not first: first=i
			var lean=rad_to_deg(b.node.basis.y.angle_to(Vector3.UP))
			tilt=maxf(lean,tilt)
			file.store_csv_line(PackedStringArray([i,g.speed,g.measured,b.node.position.x,b.node.position.z,dist,rad_to_deg(b.node.rotation.y),lean]))
		file.close()
		print("TRIAL x=",spec[2]," approach=",approach," min=",low," first=",first," d=",b.node.position.distance_to(start)," yaw=",rad_to_deg(b.node.rotation.y)," max roll=",tilt," broken=",b.broken)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	quit()
