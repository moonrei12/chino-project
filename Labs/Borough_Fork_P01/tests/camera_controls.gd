extends "res://tests/flight_check.gd"

func mouse_at(p:Vector2,down:bool):
	var event=InputEventMouseButton.new()
	event.device=61
	event.position=p
	event.global_position=p
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	root.push_input(event,true)

func press_at(p:Vector2):
	mouse_at(p,true)
	await ticks(2)
	mouse_at(p,false)
	await ticks(2)

func run():
	set_meta("recorded_keys",{})
	set_meta("camera_test",true)
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(true)
	var ui=g.view_panel
	if "saved" in OS.get_cmdline_user_args():
		check("separate process",ui.values==[36.5,39.,72.,-18.,.8,1.3] and g.camera.fov==39.,ui.values)
		current_scene.queue_free()
		await process_frame
		OS.delay_msec(250)
		await process_frame
		print("DONE failures=",failures)
		quit(failures)
		return
	ui.apply(ui.DEFAULT)
	ui.save()
	await ticks(5)
	check("base",g.camera.fov==33. and g.camera.position.is_equal_approx(g.tank.position+Vector3(10.,42.,18.8)),g.camera.position)
	await tap(KEY_C)
	check("open",ui.panel.visible and not ui.launcher.visible and ui.panel.get_global_rect().end.x<=root.size.x+1,[ui.panel.get_global_rect(),root.size])
	# Keep GPU readback and PNG encoding outside the frame timing interval.
	await ticks(45)
	begin("camera_open_on")
	await ticks(360)
	finish()
	await snap("panel_open")
	var original=g.camera.position
	await press_at(ui.sliders[0].get_global_rect().get_center())
	ui.sliders[1].value=39.
	ui.sliders[2].value=72.
	ui.sliders[3].value=-18.
	ui.sliders[4].value=.8
	ui.sliders[5].value=1.3
	await ticks(8)
	check("preview",g.camera.position!=original and ui.values[0]!=42. and g.camera.fov==39. and g.detonations==0 and g.shots.is_empty(),[ui.values,g.camera.position])
	var pose=g.camera.transform
	await tap(KEY_C)
	check("close",not ui.panel.visible and pose.is_equal_approx(g.camera.transform))
	await press_at(ui.launcher.get_global_rect().get_center())
	check("launcher",ui.panel.visible)
	await press_at(ui.save_button.get_global_rect().get_center())
	check("save",not ui.last_error and ui.saved==ui.values and g.detonations==0 and not g.pending_fire)
	await snap("panel_saved")
	ui.apply(ui.DEFAULT)
	await press_at(ui.revert_button.get_global_rect().get_center())
	check("revert",g.camera.transform.is_equal_approx(pose))
	await tap(KEY_ESCAPE)
	check("escape",not ui.panel.visible)
	await boot(true)
	ui=g.view_panel
	check("reload",g.camera.transform.is_equal_approx(pose) and g.camera.fov==39.,ui.values)
	await tap(KEY_C)
	ui.sliders[1].value=29.
	var shortcut=InputEventKey.new()
	shortcut.device=61
	shortcut.physical_keycode=KEY_S
	shortcut.keycode=KEY_S
	shortcut.ctrl_pressed=true
	shortcut.pressed=true
	root.push_input(shortcut,true)
	await ticks(2)
	check("ctrl save",ui.saved[1]==29. and ui.saved==ui.values)
	ui.apply([36.5,39.,72.,-18.,.8,1.3])
	ui.save()
	ui.apply(ui.DEFAULT)
	await tap(KEY_C)
	await ticks(10)
	await snap("panel_closed")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)