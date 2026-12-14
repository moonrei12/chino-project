extends "res://tests/flight_check.gd"

# Hold the world still and sample a patch of street directly behind the hull.
func capture(tag):
	await ticks(3)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(tag,image.save_png(out+tag+".png")==OK)
	return image

func run():
	var before="before" in OS.get_cmdline_user_args()
	out+="dust_fan/"+("before/" if before else "after/")
	DirAccess.make_dir_recursive_absolute(out)
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	g.set_physics_process(false)
	g.hud.get_parent().visible=false
	var center=Vector3(0,0,74)
	var camera=Camera3D.new()
	g.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=18.
	camera.position=center+Vector3.UP*22.
	camera.look_at(center,Vector3.FORWARD)
	camera.make_current()
	for i in 3:
		place(center,[0.,PI*.5,-.64][i])
		g.scene_fx.clear()
		var base=await capture(str(i)+"_base")
		var axis=g.tank.global_basis
		g.scene_fx.emit_at(g,g.tip_node.to_global(g.tip_offset),-axis.z,false)
		var elapsed=0.
		for ms in [150,420,850,1250,1900]:
			g.scene_fx.step(g,ms*.001-elapsed)
			elapsed=ms*.001
			var frame=await capture("%d_%d"%[i,ms])
			var total=0.
			var changed=0
			for row in 32:
				for col in 40:
					var world=center+axis*Vector3((col-19.5)*.08,.1,3.68+row*.092)
					var uv=camera.unproject_position(world)/root.get_visible_rect().size
					var at=Vector2i(uv*Vector2(frame.get_size()))
					if not Rect2i(Vector2i.ZERO,frame.get_size()).has_point(at):
						check("in viewport",false,[uv,at])
						quit(1)
						return
					var diff=absf(frame.get_pixelv(at).get_luminance()-base.get_pixelv(at).get_luminance())
					total+=diff
					if diff>.025:changed+=1
			print("REAR ",i," ",ms," ",changed,"/1280 mean ",total/1280.)
			if not before and ms in [420,850]:check("rear street dust",changed>140,changed)
		g.scene_fx.step(g,1.1)
		check("cleared",g.scene_fx.pool.all(func(f):return not f.node.visible))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
