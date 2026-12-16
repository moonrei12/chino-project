extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(95)
	var fx=g.get_node("DistrictVisuals")
	check("lut",g.env.adjustment_color_correction is Texture3D)
	for mode in [1,0,2]:
		if mode==0:await tap(KEY_O)
		elif mode==2:await tap(KEY_I)
		check("mode",fx.mode==mode)
		await ticks(84)
		await snap(tag+"_day"+str(mode))
	g._set_night(true)
	for mode in [2,1]:
		if mode==1:await tap(KEY_I)
		await ticks(99)
		check("GI_switch",g.env.sdfgi_enabled==(mode==2))
		check("cookie",(g.lights[0].light_projector!=null)==(mode==2))
		await snap(tag+"_night"+str(mode))
	g._set_night(false)
	await ticks(25)
	key(KEY_W)
	await ticks(224)
	key(KEY_W,false)
	await ticks(25)
	check("tracks",fx.stamps>0,fx.stamps)
	await snap(tag+"_tracks")
	check("trail_limit",fx.trail.size()==28)
	check("moving_sky",fx.drift.length()>1.)
	if fx.stamps>0:
		var d=fx.trail[0]
		g.roadbed.dent(d.global_position)
		check("cut",not d.visible)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
