extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",17)
	for gain in [1.,1.5]:
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.crowd.toggle()
		for flex in g.track_rigs: flex.enabled=gain>1.
		g.turret.rotation.y=0.
		g.pan_target=0.
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var cam=Camera3D.new()
		g.tank_mesh.add_child(cam)
		cam.position=Vector3(6.9,1.05,0.)
		cam.look_at(g.tank_mesh.to_global(Vector3(0,.66,0)),Vector3.UP)
		cam.fov=32.
		cam.current=true
		await ticks(8)
		place(g.tank.position,0,10.)
		key(KEY_W)
		await ticks(75)
		key(KEY_W,false)
		g.set_physics_process(false)
		g.tank.reset_physics_interpolation()
		await ticks(4)
		await snap("flex_"+str(int(gain*10)))
		print(g.track_rigs[1].heights)
		print(gain," ",g.tank.position," ",g.tank_mesh.rotation," ",g.tank_mesh.position)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
