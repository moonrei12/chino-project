extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	var args=OS.get_cmdline_user_args()
	var film="film" in args
	var side="side" in args
	var moving="moving" in args
	var closeup="closeup" in args or moving
	var profile="profile" in args
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(not (closeup or side))
	if closeup:
		g.crowd.toggle()
		place(Vector3(0,0,76 if moving else 12))
	if side:
		place(Vector3(0,0,80))
		g.crowd.alive.fill(false)
		actor(0,Vector3(0,0,67))
	if "dusk" in args:g._set_night(true)
	g.view_panel.apply([18.,36.,47.,38.5,0.,0.])
	if moving:
		g.view_panel.apply([21.,40.,49.,34.,0.,2.])
	elif closeup or side:
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.position=Vector3(8.25,4.3,4.9)
		cam.fov=43.
		cam.look_at(Vector3(0,.98,7.3))
		if side:
			cam.position=Vector3(8.65,8.6,78.5)
			cam.fov=61.
			cam.look_at(Vector3(0,4.8,68.95))
		cam.make_current()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	if not profile:g.hud.get_parent().visible=false
	await ticks(15)
	if profile:begin("burstfx_rush")
	var start=g.tank.global_position
	var num_chips=0
	var baseline={}
	if side:
		for piece in g.pool:baseline[piece.get_instance_id()]=piece.mesh
	var count=0
	var max_h=0.
	var max_active=0
	var title="wind_" if closeup else ("night_" if "dusk" in args else "burst_")
	title="side_" if side else ("moving_" if moving else title)
	out+="dust_fan/" if "dust_fan" in args else "recoil/"
	DirAccess.make_dir_recursive_absolute(out+"fx_frames/")
	var snapframes=[14,16,18,21,24,29,36,43,55,65,77,92,108,155,205]
	if moving:key(KEY_W)
	for frame in 244:
		if frame==(43 if moving else 15):fire_click()
		if profile and frame in [52,92,134,175]:fire_click()
		await physics_frame
		if frame==(44 if moving else 16):
			print("WIND ",g.bits.last_gust, " | ",g.bits.organic.size())
			count=g.bits.last_gust.get("Leaf",0)+g.bits.last_gust.get("Twig",0)
		if frame in ([46,52,57,64] if moving else [18,24,29,36]):
			for f in g.bits.organic:max_h=maxf(max_h,f.at.y)
		if frame==35 and side:
			num_chips=g.fragments.filter(func(f):return f.has("base_mesh") and f.node.mesh in g.scene_fx.chips).size()
		if frame%5==0:max_active=maxi(max_active,g.scene_fx.pool.filter(func(f):return f.node.visible).size())
		if not headless and not profile and ((film and frame%2==0) or frame in snapframes):
			await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			if film and frame%2==0:img.save_jpg(out+"fx_frames/"+title+"%03d.jpg"%(frame/2),.96)
			if frame in snapframes:img.save_png(out+title+"%d.png"%frame)
	if side:
		check("irregular chips",num_chips==20,num_chips)
		check("restored meshes",g.pool.size()==72 and g.pool.all(func(n):return n.mesh==baseline.get(n.get_instance_id())),g.pool.size())
	if profile:finish()
	if closeup:check("isolated gust",g.detonations==0 and max_active==1,[g.detonations,max_active])
	else:check("real shot and impact",g.detonations>=1 and max_active>=2,[g.detonations,max_active])
	if moving:check("motion",start.distance_to(g.tank.global_position)>4.)
	else:check("bounded floor drift",start.distance_to(g.tank.global_position)>.005 and start.distance_to(g.tank.global_position)<=g.shot_pose.fires*.16 and g.speed==0.,g.tank.global_position-start)
	check("loose objects in air",count>0 and max_h>.12,[count,max_h])
	if not profile:await ticks(18)
	if not profile:check("effects retired",g.scene_fx.pool.all(func(f):return not f.node.visible))
	current_scene.queue_free()
	await process_frame
	# Let the audio mix thread release the scene's streaming voices.
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
