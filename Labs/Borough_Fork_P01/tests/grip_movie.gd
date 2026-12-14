extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var pre="pre" in OS.get_cmdline_user_args()
	var dir=out+("before" if pre else "after")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var frame=0
	for code in [21,22]:
		await boot(code)
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		g.inspect_side=false
		g.steep=true
		await ticks(12)
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.position=Vector3(-2.4,14.2,45.5) if code==21 else Vector3(2.3,20.,47.)
		cam.look_at(Vector3(-2.4,.8,34.8) if code==21 else Vector3(0,0,35.))
		cam.fov=53.
		cam.current=true
		await ticks(5)
		key(KEY_W)
		for k in (82 if code==21 else 113):
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(dir+"/%04d.jpg"%frame,.95)!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		key(KEY_W,false)
		print("SHOT ",code," ",[g.tank.position,g.tank.rotation_degrees.y,frame])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)