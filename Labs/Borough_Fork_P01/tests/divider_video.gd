extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var frame=0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"angles"))
	for take in 3:
		await boot(0 if take==2 else 4)
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var b=g.concrete.blocks[0] if take!=2 else g.concrete.blocks.filter(func(p):return p.small and p.node.position.x>2. and p.node.position.x<5.)[0]
		var base=b.body.position-Vector3.UP*b.size.y*.5
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.fov=46.
		cam.position=base+(Vector3(7.25,3.75,-5.65) if take!=1 else Vector3(7.,6.5,-3.5))
		if take==2: cam.position=base+Vector3(-5.2,4.6,-6.35)
		cam.look_at(base+Vector3(.58 if take!=1 else 1.15,.63,-.05))
		cam.current=true
		var start=base+Vector3(2.48 if take==1 else 0.,0,7.)
		start.y=0.
		place(start)
		await ticks(6)
		var lean=0.
		var max_loss=0.
		for j in 111:
			if j==8:
				place(start,0.,4. if take!=2 else 3.)
				key(KEY_W)
			if j==(44 if take==2 else 37):
				key(KEY_W,false)
				key(KEY_SPACE)
			await RenderingServer.frame_post_draw
			lean=maxf(lean,rad_to_deg(b.node.basis.y.angle_to(Vector3.UP)))
			max_loss=maxf(max_loss,g.concrete.loss)
			var result=root.get_texture().get_image().save_jpg(out+"angles/%04d.jpg"%frame,.95)
			if result!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		key(KEY_SPACE,false)
		check("take "+str(take),not b.broken and b.body.position.z<base.z-.25 and b.vel.length()<.15,[b.body.position,lean,max_loss])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(330)
	await process_frame
	print("DONE failures=",failures," frames=",frame)
	quit(failures)
