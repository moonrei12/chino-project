extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var frame=0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"angles"))
	for code in [26,21,22,23,24,25]:
		await boot(code)
		g.inspect_side=code!=22  # Preserve close-ups for the diagnostic reel.
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		if code==22:
			g.inspect_side=false
			g.steep=true
		await ticks(10)
		key(KEY_W)
		await ticks({26:6,21:6,22:85,23:156,24:160,25:118}[code])
		var count={26:69,21:75,22:85,23:85,24:162,25:80}[code]
		var x=0.
		for i in count:
			await RenderingServer.frame_post_draw
			x=maxf(x,absf(g.balance.side_v))
			if root.get_texture().get_image().save_jpg(out+"angles/%04d.jpg"%frame,.95)!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		key(KEY_W,false)
		var a=g.balance
		check("clip "+str(code),{26:x<.001,21:x<.05,22:absf(g.tank.rotation_degrees.y)<.1,23:a.impact>1. and a.rigid==null,24:a.tipped,25:a.belly>.8}[code],[frame,a.impact,a.peak_roll,x,g.tank.rotation_degrees])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(310)
	await process_frame
	print("DONE failures=",failures," frames=",frame)
	quit(failures)