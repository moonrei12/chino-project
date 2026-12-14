extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	g.motors.muted=true
	var pose=g.shot_pose
	for j in 3:
		place(Vector3(0.,0.,77.),[0.,-PI/2.,PI][j])
		g.turret.rotation.y=0.
		g.pan_target=g.tank.rotation.y
		g.cooldown=0.
		await ticks(4)
		var origin=g.tank.position
		var count=pose.fires
		var axis=g.guide.visual_tip.global_basis.z.slide(Vector3.UP).normalized()
		fire_click()
		var sample=[]
		var peak=0.
		var tilt=0.
		var max_slip=0.
		for k in 37:
			await physics_frame
			peak=maxf(peak,pose.amount)
			tilt=maxf(tilt,pose.body.rotation.length())
			max_slip=maxf(max_slip,axis.cross(g.tank.position-origin).length())
			if k in [0,4,8,14,20,27,36]:sample.append(snappedf(pose.amount,.001))
		var shift=g.tank.position-origin
		check("cycle "+str(j),pose.fires==count+1 and peak>.39 and tilt>.009 and sample[2]>sample[3] and sample[3]>sample[4] and pose.amount==0. and pose.slide.transform==pose.slide_bind and pose.body.transform==pose.body_bind,[sample,tilt])
		check("push "+str(j),shift.dot(axis)>.02 and shift.length()<.15 and max_slip<.001 and g.speed==0.,shift)
	g.cooldown=0.
	place(Vector3(0,0,g.ROAD_Z-3.24))
	g.pan_target=0.
	g.turret.rotation.y=0.
	await ticks(4)
	var limit=g.tank.position
	fire_click()
	await ticks(32)
	check("obstruction",pose.stopped and g.tank.position.z-limit.z<.075 and g._clear(g.tank,g.hull_col,g.tank.transform),[pose.stopped,limit,g.tank.position,g.hull_col.shape.size])
	place(Vector3(0,0,74))
	g.cooldown=0.
	fire_click()
	await ticks(4)
	g.reset_motion()
	check("reset",not pose.active and not pose.applied and pose.slide.transform==pose.slide_bind and pose.body.transform==pose.body_bind)
	var count=pose.fires
	g._fire({"blocked":true})
	await ticks(3)
	check("reject",count==pose.fires and not pose.active)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
