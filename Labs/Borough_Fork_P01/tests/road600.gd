extends "res://tests/long_road.gd"

func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.supply.rng.seed=1556
	var prefs=g.view_panel.values.duplicate()
	print("CAMERA ",prefs," post tick")
	await ticks(10)
	print("IN USE ",g.view_panel.values)
	g.mouse_active=false
	check("exact 600",g.road600 and g.wave.remaining==600 and g.crowd.counts()==Vector2i.ZERO and g.wave.people.instance_count==600 and g.wave.pos.size()==600,[g.wave.remaining,g.crowd.counts(),g.wave.count_in_view(g.camera),g.tank.position])
	await snap("j_start")
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await ticks(54)
	var at_rest=g.wave.count_in_view(g.camera)
	begin("j600_packed")
	await ticks(162)
	finish()
	check("all slots retained",g.wave.remaining==600 and g.wave.count_in_view(g.camera)==600,[at_rest,g.wave.count_in_view(g.camera)])
	await snap("j_full")
	key(KEY_W)
	var start=g.tank.position.z
	var cap=0
	begin("j600_rush")
	for j in 450:
		await physics_frame
		cap=maxi(cap,g.wave.remaining)
	finish()
	key(KEY_W,false)
	check("push through",cap==600 and g.wave.remaining<590 and g.wave.remaining>=0 and start-g.tank.position.z>40.,[cap,g.wave.remaining,start-g.tank.position.z])
	await snap("j_through")
	key(KEY_W)
	var low=601
	var high=0
	var frames=0
	begin("j600_flow_rush")
	for j in 650:
		await physics_frame
		var live=g.wave.count_in_view(g.camera)
		if g.supply.steady:
			frames+=1
			low=mini(low,live)
			high=maxi(high,live)
		if j%120==0:print("TRACK ",j," ",live," ",g.wave.remaining," ",g.tank.position)
	finish()
	key(KEY_W,false)
	check("steady",frames>=200 and low>=50 and high<=60 and g.wave.remaining==g.wave.down.count(0.),[frames,low,high,g.supply.supplied,g.tank.position])
	await snap("j_steady")
	await course(KEY_R)
	check("leave trial",not g.road600 and g.wave==null and g.tank.position.z==0.)
	g.crowd.toggle()
	g.set_physics_process(false)
	g.hud.get_parent().visible=false
	g.view_panel.apply(prefs)
	# Recreate a deck edge behind a terrace. Find a position with a clear centre.
	var block=g.cover.groups.filter(func(s):return s.root.position.is_equal_approx(Vector3(17.5,0,17)))[0]
	var edge=0.
	for j in 200:
		var z=-3.+j*.05
		place(Vector3(12.8,0,z),PI)
		g._update_camera(1.)
		var inv=block.root.global_transform.affine_inverse()
		if block.box.intersects_segment(inv*g.camera.global_position,inv*g.tank.to_global(Vector3(0,1.6,0)))!=null:
			edge=z
			break
	place(Vector3(12.8,0,edge-.35),PI)
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	var inv=block.root.global_transform.affine_inverse()
	var deck_clear=block.box.intersects_segment(inv*g.camera.global_position,inv*g.tank.to_global(Vector3(0,1.6,0)))==null
	g.cover.enabled=false
	g.cover.step(g,1.)
	await ticks(8)
	await snap("partial_before")
	g.cover.enabled=true
	var mids=[]
	for j in 18:
		g.cover.step(g,1./60.)
		mids.append(snappedf(block.mix,.01))
		if j==3:await snap("partial_mid")
	check("partial only and smooth",deck_clear and block.mix==1. and mids[3]>.1 and mids[3]<.8,[edge,g.tank.position,g.cover.active,block.radius,mids])
	await ticks(4)
	await snap("partial_after")
	place(Vector3(0,0,40))
	g._update_camera(1.)
	for j in 3:g.cover.step(g,1./60.)
	check("gap held",block.mix>.95,block.mix)
	for j in 20:g.cover.step(g,1./60.)
	check("restored",block.mix==0. and g.cover.active==0,block.mix)
	g.set_physics_process(true)
	await course(KEY_J)
	check("reenter",g.wave.count_in_view(g.camera)==600 and g.wave.remaining==600 and g.wave.capacity==600 and g.crowd.counts()==Vector2i.ZERO,[g.wave.count_in_view(g.camera),g.tank.position])
	await course(KEY_H)
	check("original horde",not g.road600 and g.wave.remaining==660,[g.wave.remaining,g.tank.position])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
