extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	var keys={}
	set_meta("recorded_keys",keys)
	g.mouse_active=false
	var a=g.get_node("Apex")
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.current=true
	cam.fov=35.
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	var out_file=FileAccess.open("res://_qa/corner_show.rgb",FileAccess.WRITE)
	await ticks(26)
	var total=0
	for i in 318:
		if i<149:
			var z=smoothstep(52.,148.,float(i))
			cam.global_position=a.to_global(Vector3(1.15+1.26*z,6.35+1.62*z,6.29+5.29*z))
			cam.look_at(a.to_global(Vector3(0.,5.32-2.18*z,2.08)))
		elif i<248:
			if i==149:
				check("wind_in_closeup",a.sheets.emitted>=3 and a.wind_clock>4.,[a.sheets.emitted,a.wind_clock])
			if i==167:keys[KEY_W]=true
			var t=g.tank_mesh.get_global_transform_interpolated()
			cam.global_position=t*Vector3(1.97,3.42,7.03)
			cam.look_at(t*Vector3(0.,1.96,3.))
		else:
			if i==248:
				keys.clear()
				keys[KEY_SPACE]=true
				g.facades.open(a.facade_ids[0],0,.87)
				await ticks(115)
			var side=lerpf(-3.9,1.6,smoothstep(248.,318.,float(i)))
			cam.global_position=a.to_global(Vector3(side,6.3,9.71))
			cam.look_at(a.to_global(Vector3(0.,2.73,1.68)))
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		out_file.store_buffer(img.get_data())
		total+=1
	out_file.close()
	print("FILM ",root.size," ",total)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(330)
	quit(0)