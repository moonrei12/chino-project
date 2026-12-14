extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var frame=0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"angles"))
	for code in [14,1,11,2,12]:
		await boot(code)
		for layer in g.get_children():
			if layer is CanvasLayer:
				for n in layer.get_children():
					if n!=g.info and n is CanvasItem: n.hide()
		g.diagnostic=true
		g.info.modulate.a=0.
		g.hud.modulate.a=0.
		g.hint.modulate.a=0.
		g.info.position=Vector2(30,22)
		g.info.add_theme_font_size_override("font_size",22)
		await ticks(12)
		key(KEY_W)
		await ticks(130 if code!=14 else 155)
		var peak=0.
		var blocked=false
		var back=false
		var count={14:97,1:95,11:50,2:148,12:205}[code]
		for i in count:
			await RenderingServer.frame_post_draw
			peak=maxf(peak,g.tank_mesh.position.y)
			blocked=blocked or g.terrain.blocked
			back=back or g.speed<-.1
			var img=root.get_texture().get_image()
			var result=img.save_jpg(out+"angles/%04d.jpg"%frame,.95)
			if result!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		key(KEY_W,false)
		check("clip "+str(code),{14:peak>.8,1:peak>.42,11:blocked,2:peak>2.3,12:back}[code],[frame,peak,blocked,back])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures," frames=",frame)
	quit(failures)
