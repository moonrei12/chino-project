extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(20)
	for k in [KEY_0,KEY_0,KEY_0,KEY_9,KEY_9,KEY_9,KEY_9,KEY_9,KEY_R,KEY_9]:
		var n=g.vehicle_lane
		var a=g.vehicle_angle
		await tap(k)
		while current_scene==null: await process_frame
		g=current_scene
		await ticks(6)
		if k==KEY_9: check("model",g.vehicle_lane==(n+1)%5 and g.vehicle_angle==a)
		if k==KEY_0: check("angle",g.vehicle_lane==n and g.vehicle_angle==(a+1)%3)
		if k==KEY_R: check("road",g.vehicle_lane==-1 and g.crowd.parked.size()==7)
		if g.vehicle_lane>=0: check("default",g.coaches.size()==1 and not g.inspect_side)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
