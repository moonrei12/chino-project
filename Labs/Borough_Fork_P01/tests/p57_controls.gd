extends "res://tests/p56_live.gd"

func point_at(direction):
	var ev=InputEventMouseMotion.new()
	ev.device=61
	ev.position=g.camera.unproject_position(g.walker.global_position+direction)
	g._unhandled_input(ev)

func path_segment(label,forward,side,ticks_count,dir,fast=false):
	var keys=get_meta("recorded_keys")
	keys[KEY_W]=forward>0
	keys[KEY_S]=forward<0
	keys[KEY_D]=side>0
	keys[KEY_A]=side<0
	keys[KEY_SHIFT]=fast
	point_at(dir*4.)
	var start:Vector3=g.foot.position
	await ticks(ticks_count)
	var distance:Vector3=g.foot.position-start
	var axis=dir.cross(Vector3.UP)*side+dir*forward
	var expected=axis.normalized()*ticks_count*(4.6 if fast else 1.65)/60.
	check(label,g.walker.global_basis.z.normalized().dot(dir)>.999 and distance.distance_to(expected)<.011,[distance,expected,g.movement.current_animation,g.movement.get_playing_speed()])

func run():
	var tag=OS.get_cmdline_user_args()[0]
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(80)
	var base_height=g.camera.position.y-g.tank.position.y
	var base_view=g.camera.basis
	var base_fov=g.camera.fov
	var original_settings=g.view_panel.values.duplicate()
	await tap(KEY_F)
	await ticks(12)
	check("exited",g.on_foot)
	var foot_height=g.camera.position.y-g.foot.position.y
	check("foot_height",is_equal_approx(foot_height,base_height*.70),[base_height,foot_height])
	check("foot_view",g.camera.basis.is_equal_approx(base_view) and g.camera.fov==base_fov)
	check("avatar_scale",g.walker.scale.is_equal_approx(Vector3.ONE*1.2),g.walker.scale)
	var pos=g.tank.position
	var ahead=-g.tank.global_basis.z
	var right=g.tank.global_basis.x
	for d in [ahead,right,-ahead,-right]:
		await path_segment("turn_in_place",0,0,3,d)
	var frozen=g.officer.face
	point_at(Vector3.ZERO)
	await ticks(3)
	check("cursor_at_feet",g.officer.face.is_equal_approx(frozen))
	await path_segment("forward",1,0,9,ahead)
	await path_segment("turn_with_W_held",1,0,7,right)
	await snap(tag+"_turn")
	await path_segment("back", -1,0,7,right)
	await path_segment("left",0,-1,9,right)
	await path_segment("right",0,1,9,right)
	await path_segment("normalised",1,1,5,ahead)
	await path_segment("diagonal_return",-1,-1,5,ahead)
	await path_segment("run",1,0,5,ahead,true)
	await path_segment("reverse_run",-1,0,5,ahead,true)
	get_meta("recorded_keys").clear()
	await tap(KEY_2)
	await path_segment("rifle_side",0,1,5,ahead)
	check("reversed",g.movement.get_playing_speed()<0.)
	await path_segment("rifle_other_side",0,-1,5,ahead)
	check("normal",g.movement.get_playing_speed()>0.)
	get_meta("recorded_keys").clear()
	await ticks(12)
	var p=g.camera.unproject_position(g.walker.global_position+ahead*4.)
	button(p,MOUSE_BUTTON_RIGHT,true)
	button(p,MOUSE_BUTTON_LEFT,true)
	await path_segment("moving_and_firing",1,0,13,ahead)
	check("fire",g.officer.shots[1]>=2 and g.officer.overlay.is_playing(),g.officer.shots)
	button(p,MOUSE_BUTTON_LEFT,false)
	button(p,MOUSE_BUTTON_RIGHT,false)
	get_meta("recorded_keys").clear()
	await ticks(60)
	begin(tag+"_turns")
	for i in 10:
		await path_segment("turn"+str(i),1,0,12,ahead if i%2==0 else -ahead)
	get_meta("recorded_keys").clear()
	finish()
	check("parked",g.tank.position.distance_to(pos)<.01)
	await tap(KEY_F)
	check("boarded",not g.on_foot)
	var restored=g.camera.position.y-g.tank.position.y
	check("restored",is_equal_approx(restored,base_height) and g.view_panel.values==original_settings,restored)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
