extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var frame=0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"angles"))
	for take in 2:
		await boot(4)
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.fov=46.
		cam.position=Vector3(6.1,3.55,21.1) if take==0 else Vector3(7.2,4.25,18.95)
		cam.look_at(Vector3(0,.83,24.55))
		cam.current=true
		place(Vector3(1.15,0,32.) if take==0 else Vector3(0,0,36.))
		await ticks(6)
		for j in (106 if take==0 else 159):
			if take==0:
				if j==12:
					place(Vector3(1.15,0,32.),0.,4.)
					key(KEY_W)
				if j==56: key(KEY_W,false)
			elif j==22: g.pending_fire=true
			await RenderingServer.frame_post_draw
			var result=root.get_texture().get_image().save_jpg(out+"angles/%04d.jpg"%frame,.95)
			if result!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		var b=g.concrete.blocks[0]
		check("take "+str(take),b.broken==(take==1) and (take==1 or b.node.position.z<23.9),[b.broken,b.node.position])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(330)
	await process_frame
	print("DONE failures=",failures," frames=",frame)
	quit(failures)
