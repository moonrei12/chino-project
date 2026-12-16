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
	root.grab_focus()
	await RenderingServer.frame_post_draw
	print("PLAY READY ",root.size," FSR ",root.scaling_3d_scale," crowd ",g.crowd.enabled," SSR ",g.env.ssr_max_steps)
	while is_instance_valid(g) and current_scene==g:
		root.title="Borough P12 | FSR 80%% | %d FPS" % Engine.get_frames_per_second()
		await create_timer(1.0).timeout