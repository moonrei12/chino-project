extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	place(Vector3(0,0,77))
	g.view_panel.apply([14.,40.,49.,36.,0.,3.])
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	g.hud.get_parent().visible=false
	await ticks(14)
	out+="dust_fan/"
	DirAccess.make_dir_recursive_absolute(out+"traces")
	var rec=AudioEffectRecord.new()
	rec.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,rec)
	rec.set_recording_active(true)
	var visible_count=0
	var long_tail=0.
	var previous=Vector3.ZERO
	var moving=false
	for i in 156:
		g.coax.held=(i>=16 and i<58) or (i>=82 and i<134)
		await physics_frame
		var fx=g.coax.trails
		for m in fx.pool:
			if m.visible:
				visible_count+=1
				long_tail=maxf(long_tail,m.material_override.get_shader_parameter("stroke").length())
				if m==fx.pool[0]:
					if previous!=Vector3.ZERO and m.position.distance_to(previous)>.1:moving=true
					previous=m.position
		if not headless:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out+"traces/%03d.jpg"%i,.96)
	rec.set_recording_active(false)
	var sound=rec.get_recording()
	if sound:check("recorded",sound.save_to_wav(out+"secondary.wav")==OK,sound.get_length())
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	check("short isolated 3D traces",long_tail>0. and long_tail<1.33 and visible_count>15 and moving and g.guide.trail.is_empty(),[visible_count,long_tail,g.coax.shots])
	check("retired",not g.coax.trails.pool.any(func(m):return m.visible))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
