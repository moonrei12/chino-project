extends "res://tests/p56_live.gd"

func mouse(at,btn,down):
	var event=InputEventMouseButton.new()
	event.device=61
	event.button_index=btn
	event.position=at
	event.pressed=down
	event.button_mask=(MOUSE_BUTTON_MASK_RIGHT if btn==MOUSE_BUTTON_LEFT or down else 0) | (MOUSE_BUTTON_MASK_LEFT if btn==MOUSE_BUTTON_LEFT and down else 0)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run():
	var tag=OS.get_cmdline_user_args()[0]
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(72)
	await tap(KEY_F)
	await ticks(18)
	var unit=g.officer
	var s=g.surface_hits
	check("foot",g.on_foot and unit.mode==0)
	var px=ground_target()
	mouse(px,MOUSE_BUTTON_RIGHT,true)
	await ticks(9)
	check("RMB",unit.aiming and g.movement.current_animation=="pistol_aim" and unit.shots==[0,0])
	await tap(KEY_2)
	await ticks(7)
	check("2",unit.mode==1 and s.selected==1 and unit.aiming and g.movement.current_animation=="rifle_aiming_idle")
	await snap(tag+"_2")
	mouse(px,MOUSE_BUTTON_LEFT,true)
	await ticks(26)
	mouse(px,MOUSE_BUTTON_LEFT,false)
	var n=unit.shots[1]
	await ticks(15)
	check("automatic",n>=2 and unit.shots==[0,n] and not s.held and unit.aiming,unit.shots)
	await tap(KEY_1)
	await ticks(7)
	check("1",unit.mode==0 and s.selected==0 and unit.aiming and g.movement.current_animation=="pistol_aim")
	await snap(tag+"_1")
	mouse(px,MOUSE_BUTTON_LEFT,true)
	await ticks(27)
	mouse(px,MOUSE_BUTTON_LEFT,false)
	check("single",unit.shots==[1,n] and s.count[0]==1 and s.count[1]>=2,[unit.shots,s.count])
	mouse(px,MOUSE_BUTTON_RIGHT,false)
	await ticks(60)
	check("release",not unit.aiming and not s.held and not s.queued and g.movement.current_animation=="pistol_idle")
	await tap(KEY_F)
	check("return",not g.on_foot and not g.coax.held and not g.pending_fire)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
