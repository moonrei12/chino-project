extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	var args=OS.get_cmdline_user_args()
	var film="film" in args
	var closeup="closeup" in args
	var profile="profile" in args
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(not closeup)
	if closeup:
		g.crowd.toggle()
		place(Vector3(0,0,12))
	if "dusk" in args:g._set_night(true)
	g.view_panel.apply([18.,36.,47.,38.5,0.,0.])
	if closeup:
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.position=Vector3(8.25,4.3,4.9)
		cam.fov=43.
		cam.look_at(Vector3(0,.98,7.3))
		cam.make_current()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	if not profile:g.hud.get_parent().visible=false
	await ticks(15)
	if profile:begin("burstfx_rush")
	var start=g.tank.global_position
	var count=0
	var max_h=0.
	var max_active=0
	var title="wind_" if closeup else ("night_" if "dusk" in args else "burst_")
	var snapframes=[16,21,29,43,77,155]
	for frame in 244:
		if frame==15:fire_click()
		if profile and frame in [52,92,134,175]:fire_click()
		await physics_frame
		if frame==16:
			print("WIND ",g.bits.last_gust, " | ",g.bits.organic.size())
			count=g.bits.last_gust.get("Leaf",0)+g.bits.last_gust.get("Twig",0)
		if frame in [18,24,29,36]:
			for f in g.bits.organic:max_h=maxf(max_h,f.at.y)
		if frame%5==0:max_active=maxi(max_active,g.scene_fx.pool.filter(func(f):return f.node.visible).size())
		if not headless and not profile and ((film and frame%2==0) or frame in snapframes):
			await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			if film and frame%2==0:img.save_jpg(out+"fx_frames/"+title+"%03d.jpg"%(frame/2),.96)
			if frame in snapframes:img.save_png(out+title+"%d.png"%frame)
	if profile:finish()
	if closeup:check("isolated gust",g.detonations==0 and max_active==1,[g.detonations,max_active])
	else:check("real shot and impact",g.detonations>=1 and max_active>=2,[g.detonations,max_active])
	check("bounded floor drift",start.distance_to(g.tank.global_position)>.005 and start.distance_to(g.tank.global_position)<=g.shot_pose.fires*.16 and g.speed==0.,g.tank.global_position-start)
	check("loose objects in air",count>0 and max_h>.12,[count,max_h])
	if not profile:await ticks(18)
	if not profile:check("effects retired",g.scene_fx.pool.all(func(f):return not f.node.visible))
	if not profile and not film:
		await boot(false)
		g.crowd.toggle()
		g.set_physics_process(false)
		place(Vector3(0,0,73))
		var p=g.guide.visual_tip.global_position
		var fixed=[]
		for f in g.bits.items:
			if f.fixed:fixed.append([f,f.at])
		g._fire()
		var kicked=g.bits.active.values()
		check("spread throughout street",g.bits.organic.all(func(f):return f.at!=Vector3.ZERO))
		check("street scatter",g.bits.last_gust.has("Leaf") and g.bits.last_gust.has("Twig"),g.bits.last_gust)
		for i in 240:g.bits.step(1./60.,g)
		check("land and sleep",g.bits.active.is_empty(),g.bits.active.size())
		check("no damage",kicked.all(func(f):return f.damage==0. and not f.pressed))
		check("fixed",fixed.all(func(pair):return pair[0].at==pair[1]))
		var probe=g.bits.organic[0].duplicate()
		probe.uid=-1
		probe.at=Vector3(14.,.016,-21)
		g.bits.cells.get_or_add(g.bits.key(probe.at),[]).append(probe)
		g.bits.gust(g,Vector3(9.5,2.,-21))
		check("wall shelter",not g.bits.active.has(-1) and not g.flights.ray(Vector3(9.5,2.,-21),probe.at+Vector3.UP*.1).is_empty())
		for i in 22:g.scene_fx.emit_at(g,p,Vector3.FORWARD,i%2==0)
		check("bounded pool",g.scene_fx.pool.size()==12 and g.scene_fx.pool.all(func(f):return f.node.visible))
		g.scene_fx.clear()
		check("reset",g.scene_fx.pool.all(func(f):return not f.node.visible))
	current_scene.queue_free()
	await process_frame
	# Let the audio mix thread release the scene's streaming voices.
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
