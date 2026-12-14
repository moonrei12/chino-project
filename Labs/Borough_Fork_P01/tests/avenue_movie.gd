extends "res://tests/long_road.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("lab_course",17)
	set_meta("runup",true)
	await boot(false)
	g.crowd.toggle()
	g.hud.get_parent().visible=false
	g.view_panel.apply([21.,33.,56.,26.,0.,3.4])
	g._update_camera(1.)
	await ticks(28)
	key(KEY_W)
	await ticks(714)
	key(KEY_W,false)
	print("CAR ",g.tank.position," ",g.crush_count," ",g.blocked_impacts)
	await course(KEY_R)
	g.crowd.toggle()
	place(Vector3(-7.25,0,11.8),0.,3.6)
	g.view_panel.apply([14.,35.,59.,35.,0.,2.1])
	g._update_camera(1.)
	g.hud.get_parent().visible=false
	key(KEY_W)
	await ticks(142)
	key(KEY_W,false)
	print("RAILS ",g.props.filter(func(p):return p.get("catalog")=="Crowd_barrier" and p.hit).size())
	await course(KEY_G)
	g.crowd.toggle()
	var prop=g.crowd.parked.filter(func(p):return p.kind=="car")[0]
	var car=g.coaches[prop.actor_id]
	prop.node.rotation.y=PI*.5
	prop.yaw=PI*.5
	car.body.rotation.y=PI*.5
	place(Vector3(0,0,20.13))
	var cam=side(Vector3(0,0,16.95))
	await ticks(14)
	wheel(MOUSE_BUTTON_WHEEL_UP,5)
	await ticks(60)
	wheel(MOUSE_BUTTON_WHEEL_DOWN,14)
	await ticks(123)
	key(KEY_W)
	await ticks(73)
	key(KEY_W,false)
	print("SLIDE ",car.slides," ",prop.profile.peak)
	await ticks(12)
	for sound in g.motors.get_children():sound.stop()
	g.set_physics_process(false)
	await ticks(16)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(270)
	await process_frame
	quit()
