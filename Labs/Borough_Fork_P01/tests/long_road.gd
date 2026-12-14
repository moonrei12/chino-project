extends "res://tests/flight_check.gd"

func wheel(which,times=1):
	for j in times:
		var e=InputEventMouseButton.new()
		e.device=61
		e.button_index=which
		e.pressed=true
		g._unhandled_input(e)

func course(code,shift=false):
	var e=InputEventKey.new()
	e.device=61
	e.physical_keycode=code
	e.shift_pressed=shift
	e.pressed=true
	g._unhandled_input(e)
	await scene_changed
	g=current_scene
	await ticks(6)
	g.mouse_active=false

func side(pos:Vector3):
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.position=pos+Vector3(8.2,3.1,.34)
	cam.fov=39.
	cam.look_at(pos+Vector3.UP*1.55)
	cam.make_current()
	g.hud.get_parent().visible=false
	return cam

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	place(Vector3(0,0,72))
	var cam=side(Vector3(0,0,70.7))
	var a=g.articulation
	var neutral=g.tip_node.to_global(g.tip_offset)
	wheel(MOUSE_BUTTON_WHEEL_UP,20)
	await ticks(136)
	var high=g.tip_node.to_global(g.tip_offset)
	check("upper pose",a.angle==13.5 and high.y>neutral.y and g.turret.rotation.y==0.,high)
	await snap("tilt_up")
	wheel(MOUSE_BUTTON_WHEEL_DOWN,20)
	await ticks(180)
	var low=g.tip_node.to_global(g.tip_offset)
	check("lower pose",a.angle==-9. and low.y<neutral.y,low)
	await snap("tilt_down")
	wheel(MOUSE_BUTTON_MIDDLE)
	await ticks(126)
	check("neutral",absf(a.angle)<.001 and neutral.distance_to(g.tip_node.to_global(g.tip_offset))<.01,neutral)
	cam.queue_free()
	g.camera.make_current()
	g.hud.get_parent().visible=true
	await course(KEY_R,true)
	g.crowd.toggle()
	check("runup",g.tank.position.z==92.,g.tank.position)
	var last_z=g.tank.position.z
	var peak=0.
	var gap=0
	key(KEY_W)
	for j in 1370:
		await physics_frame
		var z=g.tank.position.z
		if z<-96.5:break
		if absf(z)>56. and absf(z)<90. and g.suspension.wheels.all(func(w):return not w.grounded):gap+=1
		peak=maxf(peak,(last_z-z)*60.)
		last_z=z
		if j==162:snap("avenue")
		if j==1127:snap("avenue_far")
	key(KEY_W,false)
	await ticks(12)
	check("whole road",g.tank.position.z<-96.5 and g.tank.position.z>-97.2 and gap<5 and peak>9.9,[g.tank.position,92.-g.tank.position.z,peak,gap])
	await course(KEY_G)
	g.crowd.toggle()
	var prop=g.crowd.parked.filter(func(p):return p.kind=="car")[0]
	var car=g.coaches[prop.actor_id]
	var v=0.
	var first=0.
	key(KEY_W)
	for j in 700:
		await physics_frame
		if prop.profile.peak>0. or car.velocity>0. or prop.hit:
			first=g.tank.position.z
			break
		v=g.measured
	await ticks(21)
	key(KEY_W,false)
	check("full speed encounter",first>0. and v>9.8,[prop.node.name,v,first,car.slides,prop.profile.peak])
	await snap("long_crash")
	await course(KEY_G)
	g.crowd.toggle()
	prop=g.crowd.parked.filter(func(p):return p.kind=="car")[0]
	car=g.coaches[prop.actor_id]
	# A side-on car just out of hull reach, with the moving attachment over its roof.
	prop.node.rotation.y=PI*.5
	prop.yaw=PI*.5
	car.body.rotation.y=PI*.5
	place(Vector3(0,0,20.13))
	cam=side(Vector3(0,0,16.95))
	await ticks(25)
	check("clear above roof",prop.profile.peak==0. and car.slides==0.,[prop.node.name,prop.profile.half,prop.origin,prop.profile.peak])
	wheel(MOUSE_BUTTON_WHEEL_DOWN,8)
	await ticks(114)
	check("press no slide",g.articulation.touches>0 and prop.profile.peak>.01 and car.slides<.025,[g.articulation.touches,prop.profile.peak,car.slides])
	await snap("tilt_roof")
	key(KEY_W)
	await ticks(58)
	key(KEY_W,false)
	check("push car",car.slides>.05 and prop.origin.z<14.95,[g.tank.position,prop.origin,car.slides,prop.profile.peak,prop.hit])
	await snap("tilt_contact")
	await course(KEY_R)
	g.crowd.toggle()
	var fences=g.props.filter(func(p):return p.get("catalog")=="Crowd_barrier")
	place(Vector3(-7.26,0,10.),0.,4.)
	g.view_panel.apply([14.,32.,60.,36.,0.,2.4])
	g._update_camera(1.)
	await ticks(3)
	await snap("rail_before")
	key(KEY_W)
	await ticks(98)
	key(KEY_W,false)
	await ticks(42)
	var after=g.tank.position
	var frame_cam=Camera3D.new()
	g.add_child(frame_cam)
	frame_cam.position=Vector3(-3.24,7.,7.6)
	frame_cam.look_at(Vector3(-7.8,.1,2.8))
	frame_cam.fov=42.
	frame_cam.make_current()
	g.hud.get_parent().visible=false
	await ticks(3)
	for p in fences:
		print("RAIL ",p.hit," ",p.node.position," ",p.node.get_node("Frame").rotation.z," ",p.age)
	check("both blue rails",fences.size()==2 and fences.all(func(p):return p.hit and absf(p.node.get_node("Frame").rotation.z)>1.45 and p.node.position.distance_to(p.origin)>.3),g.tank.position)
	await snap("rail_after")
	g.camera.make_current()
	frame_cam.queue_free()
	g.motors.muted=true
	await ticks(70)
	check("mute",g.motors.get_children().all(func(n):return not n.playing or n.volume_linear<.001))
	await course(KEY_H)
	place(Vector3(0,0,82))
	g.supply.enabled=true
	await ticks(72)
	check("long road crowd",g.wave.count_in_view(g.camera)>=30,[g.wave.count_in_view(g.camera),g.supply.supplied])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
