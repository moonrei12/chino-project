extends "res://tests/run.gd"

# Diagnostic overrides are confined to this SceneTree. Game files and user settings are unchanged.
func run():
	var tag=OS.get_cmdline_user_args()[0]
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})

	var arm=g.WEST
	var start_pos=g.tank.transform
	var cam=g.view_panel.values.duplicate()
	await ticks(100)
	check("native",root.scaling_3d_scale==1.0 and root.texture_mipmap_bias==0.0 and root.msaa_3d==Viewport.MSAA_2X and g.env.ssil_enabled and g.env.ssao_enabled and g.env.ssr_enabled)
	check("empty",not g.crowd.enabled)
	var optimized=g.roadbed.flat.mesh.material!=g.roadbed.mat
	check("renderer",optimized!=get_script().resource_path.ends_with("p13_prior.gd"),optimized)
	print("METRIC ",cam," scale ",root.scaling_3d_scale," AA ",root.msaa_3d," ",root.screen_space_aa," ",g.sun.directional_shadow_mode," ",g.env.ssr_max_steps)
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(60)
	begin(tag+"_junction")
	for i in 280:await process_frame
	finish()
	await snap(tag+"_junction")
	await snap(tag+"_repeat")
	g.tank.transform=start_pos
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(55)
	await snap(tag+"_start")
	var dist=0.
	var peak=0.
	var turn=false
	var brake=false
	var overlap=0
	var last_pos=start_pos.origin
	var stopped=0
	var steps=0
	begin(tag+"_drive")
	var keys=get_meta("recorded_keys")
	for i in 900:
		var p=g.tank.position
		var q=p.rotated(Vector3.UP,-deg_to_rad(g.APPROACH))
		var r=p.rotated(Vector3.UP,-deg_to_rad(arm))
		if q.z<6.:turn=true
		var angle=deg_to_rad(arm)+atan2(r.x,10.)*smoothstep(0.,6.,-r.z) if turn else deg_to_rad(g.APPROACH)
		var delta_y=angle_difference(g.tank.rotation.y,angle)-g.inertia.yaw_rate*.24
		if -r.z>=24.5:brake=true
		keys[KEY_W]=not brake
		keys[KEY_A]=not brake and delta_y>.012
		keys[KEY_D]=not brake and delta_y<-.012
		keys[KEY_SPACE]=brake
		if not g._clear(g.tank,g.hull_col,g.tank.transform):overlap+=1
		var actual=last_pos.distance_to(p)
		dist+=actual
		peak=maxf(peak,actual*216.)
		if actual<.0002 and dist>12.:stopped+=1
		else:stopped=0
		last_pos=p
		steps+=1
		if stopped>38:break
		await physics_frame
	finish()

	print("RESULT path=",dist," peak=",peak," overlap=",overlap," hits=",g.hit_count," ticks=",steps," size=",root.size)
	check("route",dist>39.0 and brake and overlap==0 and g.hit_count==0)
	check("camera",cam==g.view_panel.values)
	get_meta("recorded_keys").clear()
	await ticks(36)
	await snap(tag+"_end")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)

