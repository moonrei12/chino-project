extends SceneTree

func _initialize():
	scene_changed.connect(apply_preview)
	change_scene_to_file("res://fork.tscn")

func apply_preview():
	var g=current_scene
	if g == null or g.scene_file_path != "res://fork.tscn":return
	g.env.ssr_max_steps=28
	g.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	g.sun.directional_shadow_split_1=0.5
	root.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR
	root.scaling_3d_scale=0.8
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	root.grab_focus()
	await RenderingServer.frame_post_draw
	print("PLAY READY ",root.size," FSR ",root.scaling_3d_scale," crowd ",g.crowd.enabled," SSR ",g.env.ssr_max_steps)
	var rid=root.get_viewport_rid()
	var t=Time.get_ticks_usec()
	var gpu=0.0
	var cpu=0.0
	var count=0
	var samples=0
	var prior=root.size
	while is_instance_valid(g) and current_scene==g:
		await process_frame
		if not is_instance_valid(g) or current_scene!=g:return
		var now=Time.get_ticks_usec()
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		count+=1
		if prior!=root.size:
			prior=root.size
			print("Resize ",prior)
		if now-t>=1000000:
			var fps=1000000.0*count/(now-t)
			root.title="P12 | %d FPS | %dx%d | FSR %d%% | GPU %.1f ms" % [roundi(fps),root.size.x,root.size.y,roundi(root.scaling_3d_scale*100),gpu/count]
			if samples<90 or samples%15==0:
				print("LIVE ",samples," ",root.title," cpu %.2f"%[cpu/count]," focus ",root.has_focus()," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," active ",g.crowd.active_count," pos ",g.tank.position)
			count=0
			gpu=0.0
			cpu=0.0
			t=now
			samples+=1