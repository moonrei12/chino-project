extends "res://tests/flight_check.gd"

# Let the actual game load the player's camera before injecting recorded inputs.
func run():
	var args=OS.get_cmdline_user_args()
	var capture="capture" in args
	var street="normal" in args
	var tag="junction" if street else "play"
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.scene_fx.effect_rng.seed=1803
	g.blast.dice.seed=6058
	g.mouse_active=false
	await ticks(12)
	var view=g.view_panel
	check("profile",view.values==view.saved and view.path==view.PROFILE,[view.values,g.camera.fov,root.size])
	check("game camera",root.get_camera_3d()==g.camera and g.speed_label.is_visible_in_tree() and g.population.is_visible_in_tree())
	if not street:
		var visible=g.wave.count_in_view(g.camera)
		check("opening",g.road600 and g.wave.remaining==600 and visible>0,[g.wave.remaining,visible])
	if capture:await snap(tag+"_start")
	var r=g.scene_fx.residue
	var before=g.tank.global_position
	var tick=-1
	var seen=false
	var saw_tail=false
	var hud=true
	var best=0
	var actual=0
	key(KEY_Q)
	await ticks(80)
	if not capture:begin(tag+"_rush")
	for i in 390:
		if i==5:
			print("FRAME ",Engine.get_process_frames())
			fire_click()
		if i==18:
			g.pointer_uv=Vector2(.12,.47)
			g.mouse_active=true
		if i==88:g.mouse_active=false
		if i==156:
			key(KEY_Q,false)
			key(KEY_W)
		if i==346:key(KEY_W,false)
		await physics_frame
		if not r.smoke.is_empty():saw_tail=true
		if g.detonations>0 and tick<0:
			tick=i
			seen=g.scene_fx.billow
			print("EVENT ",tick," ",seen," road ",g.last_impact.get("road_changed",false)," ",g.last_impact.get("point"))
		if tick>=0:
			var age=i-tick
			if capture and age==34:await snap(tag+"_rise")
			if capture and age==74:await snap(tag+"_trail")
			if capture and age==122:await snap(tag+"_mist")
			if capture and age==195:await snap(tag+"_clear")
		if capture and i==320:await snap(tag+"_move")
		best=maxi(best,r.stored)
		hud=hud and g.speed_label.is_visible_in_tree() and g.population.is_visible_in_tree() and g.camera==root.get_camera_3d() and view.values==view.saved and is_equal_approx(g.camera.fov,view.saved[1])
		actual=maxi(actual,int(g.measured*100.))
	if not capture:finish()
	check("presentation",hud and seen and saw_tail,[seen,saw_tail,best])
	check("dispersed",r.smoke.is_empty() and g.scene_fx.pool.all(func(f):return not f.node.visible))
	var distance=before.distance_to(g.tank.global_position)
	check("driving",distance>.5,[distance,actual*.01,g.tank.global_position])
	print("VIEW ",view.values," CAMERA ",g.camera.global_position," RES ",root.size)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
