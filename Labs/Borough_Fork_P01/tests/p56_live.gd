extends "res://tests/p14_clock.gd"
func button(at,btn,down):
	var e=InputEventMouseButton.new()
	e.device=61
	e.position=at
	e.pressed=down
	e.button_index=btn
	g._input(e)
	g._unhandled_input(e)

func ground_target():
	for d in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		var to=g.foot.position+d*3.4
		var src=g.walker.global_position+Vector3.UP*1.35
		var h=g.surface_hits.pick(src,src.direction_to(to),src.distance_to(to)+.12,true)
		if h.get("type")=="street":return g.camera.unproject_position(to)
	return g.camera.unproject_position(g.foot.position+Vector3.RIGHT*4.)

func run():
	var tag=OS.get_cmdline_user_args()[0]
	root.title="Borough Fork P56 · "+tag
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(85)
	print("PLAYER ",g.walker.name," ",g.view_panel.values," ",root.size," ",g.coaches.size()," ",g.crowd.enabled)
	check("default",g.walker.name=="FemaleOfficer" and not g.foot.visible and not g.on_foot)
	var tankpos=g.tank.position
	await tap(KEY_F)
	await ticks(30)
	print("EXIT ",g.foot.position," tank ",tankpos)
	check("exit",g.on_foot and g.foot.visible and g.movement.current_animation=="pistol_idle" and g.officer.gear[0].is_visible_in_tree())
	if not g.on_foot:
		quit(1)
		return
	await snap(tag+"_out")
	var px=ground_target()
	button(px,MOUSE_BUTTON_RIGHT,true)
	await ticks(16)
	check("aim",g.movement.current_animation=="pistol_aim" and not g.coax.held)
	button(px,MOUSE_BUTTON_LEFT,true)
	await ticks(2)
	check("pistol",g.movement.current_animation=="pistol_shoot" and g.officer.lights[0].visible)
	await snap(tag+"_pistol")
	await ticks(29)
	button(px,MOUSE_BUTTON_LEFT,false)
	button(px,MOUSE_BUTTON_RIGHT,false)
	check("single",g.officer.shots==[1,0] and g.surface_hits.count[0]==1,g.surface_hits.count)
	await tap(KEY_2)
	await ticks(10)
	check("rifle",g.officer.gear[1].is_visible_in_tree() and not g.officer.gear[0].visible)
	button(px,MOUSE_BUTTON_LEFT,true)
	await ticks(3)
	check("action",g.movement.current_animation=="firing_rifle")
	await snap(tag+"_rifle")
	await ticks(25)
	button(px,MOUSE_BUTTON_LEFT,false)
	check("auto",g.officer.shots[1]>=3 and g.surface_hits.count[1]>=2,[g.officer.shots,g.surface_hits.count])
	var fired=g.officer.shots[1]
	await ticks(60)
	check("release",g.officer.shots[1]==fired)
	var start=g.foot.position
	var keys=get_meta("recorded_keys")
	keys[KEY_W]=true
	await ticks(19)
	print("WALK ",g.foot.position," ",g.movement.current_animation)
	check("walk",g.foot.position.distance_to(start)>.3 and g.movement.current_animation=="rifle_walk")
	keys[KEY_SHIFT]=true
	await ticks(15)
	check("run",g.movement.current_animation=="rifle_run")
	await snap(tag+"_running")
	keys.clear()
	await ticks(14)
	button(ground_target(),MOUSE_BUTTON_LEFT,true)
	keys[KEY_S]=true
	await ticks(4)
	check("moving_fire",g.officer.overlay.is_playing() and g.officer.overlay.current_animation=="firing_rifle")
	await ticks(15)
	keys.clear()
	button(px,MOUSE_BUTTON_LEFT,false)
	await ticks(60)
	check("parked",g.tank.position.distance_to(tankpos)<.05)
	begin(tag+"_foot")
	for i in 300:
		keys[KEY_W]=i%120<60
		keys[KEY_S]=not keys[KEY_W]
		if i%60==0:button(ground_target(),MOUSE_BUTTON_LEFT,true)
		if i%60==24:button(px,MOUSE_BUTTON_LEFT,false)
		await physics_frame
	keys.clear()
	finish()
	check("within",g.foot.position.distance_to(g.tank.position)<5.,g.foot.position)
	await tap(KEY_F)
	await ticks(12)
	check("remount",not g.on_foot and not g.foot.visible and not g.officer.reticle.visible and not g.surface_hits.held and not g.pending_fire)
	await tap(KEY_F)
	await ticks(12)
	check("again",g.on_foot and g.officer.mode==1 and g.movement.current_animation=="rifle_idle")
	await tap(KEY_Z)
	await ticks(6)
	check("crowd_toggle",g.crowd.enabled and g.on_foot)
	await tap(KEY_Z)
	check("crowd_off",not g.crowd.enabled)
	if "inspect" in OS.get_cmdline_user_args() and not headless:
		g.set_physics_process(false)
		var pos=g.walker.global_position
		g.walker.rotation.y=0.
		g.camera.global_position=pos+Vector3(2.7,1.78,2.4)
		g.camera.fov=34.
		g.camera.look_at(pos+Vector3.UP*.89)
		g.camera.reset_physics_interpolation()
		for k in 2:
			g.surface_hits.select_mode(k)
			g.surface_hits.step(.02)
			g.officer.reticle.hide()
			g.movement.play(g.officer.AIM[k])
			await ticks(20)
			await snap(tag+"_close_"+str(k))
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
