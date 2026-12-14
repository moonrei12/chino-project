extends "res://tests/long_road.gd"

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	g.motors.muted=true
	place(Vector3(0,0,76))
	g.view_panel.apply([18.,31.,47.,38.5,0.,0.])
	g.turret.rotation.y=-.39
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(16)
	var guide=g.guide
	var worst=0.
	var root_gap=0.
	var path_gap=0.
	var port_gap=0.
	var frames=0
	var aux=0
	var trail=0
	var previous_trace=-1
	for frame in 186:
		if frame==1:wheel(MOUSE_BUTTON_WHEEL_UP,5)
		if frame==61:wheel(MOUSE_BUTTON_WHEEL_DOWN,8)
		if frame==113:wheel(MOUSE_BUTTON_MIDDLE)
		if frame==46:key(KEY_W)
		if frame==72:key(KEY_D)
		if frame==113:key(KEY_D,false)
		if frame==125:key(KEY_W,false)
		if frame==136:key(KEY_SPACE)
		if frame==144:g.view_panel.apply([35.,36.,59.,-31.,0.,0.])
		if frame==35 or frame==106:g.pending_fire=true
		if frame%17==0:g.coax.pending=true
		await physics_frame
		if not headless:await RenderingServer.frame_post_draw
		if not guide.visible:continue
		var pts=guide.path_pixels()
		var pose=guide.visual_tip.get_global_transform_interpolated()
		var near_base=g.camera.unproject_position(pose.origin+pose.basis.z*2.8)
		var along=near_base.direction_to(g.camera.unproject_position(pose.origin))
		if pts[0].distance_to(pts[2])>4.:
			worst=maxf(worst,absf(along.cross(pts[0].direction_to(pts[2])))*100.)
			path_gap=maxf(path_gap,absf((pts[1]-pts[0]).cross(pts[0].direction_to(pts[2]))))
			root_gap=maxf(root_gap,pts[0].distance_to(g.camera.unproject_position(pose.origin)))
			frames+=1
		if previous_trace!=g.coax.shots:
			previous_trace=g.coax.shots
			var fx=g.coax.trails
			if fx.emitted>aux:
				var path=fx.paths[(fx.next+3)%4]
				if path:
					aux+=1
					port_gap=maxf(port_gap,path.start.distance_to(g.coax.visual_port.global_position))
		trail+=guide.trail.size()
		if frame in [0,33,35,74,107,149] and not headless:
			root.get_texture().get_image().save_png(out+"guide_render_"+str(frame)+".png")
	key(KEY_SPACE,false)
	check("render path",frames>=165 and worst<.01 and root_gap<.01 and path_gap<.01,[frames,worst,root_gap,path_gap])
	check("right socket",g.coax.visual_port.is_inside_tree() and g.coax.visual_port==g.guide.visual_port and aux>6 and port_gap<.0001,[aux,port_gap,trail])
	check("streaks",trail>0,trail)
	g.set_physics_process(false)
	g.hud.get_parent().visible=true
	g.camera.current=true
	g.guide.visible=true
	g.turret.rotation.y=0.
	g.articulation.reset()
	g.tank_mesh.rotation=Vector3.ZERO
	g.tank.rotation.y=0.
	g.tank.reset_physics_interpolation()
	var pos=g.tip_node.get_parent().global_position
	g.camera.position=pos+Vector3(3.2,1.85,-4.)
	g.camera.look_at(pos)
	g.camera.fov=21.
	g.camera.reset_physics_interpolation()
	g.guide.clear_fx()
	g.guide.update_view(g.camera,g.tip_node.to_global(g.tip_offset),g._predict(),0.,true)
	await ticks(5)
	await snap("fan_port_still")
	var dot_at=Vector2i(g.camera.unproject_position(g.coax.visual_port.global_position))
	var before=root.get_texture().get_image().get_pixelv(dot_at) if not headless else Color.BLACK
	g.coax.elapsed=0.
	g.coax.pending=true
	g.coax.step(g,1./60.,true)
	g.coax.present()
	await snap("fan_port_lit")
	if not headless:
		var after=root.get_texture().get_image().get_pixelv(dot_at)
		check("no overlay at socket",absf(after.r-before.r)<.08 and g.coax.shots>0,[dot_at,before,after])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
