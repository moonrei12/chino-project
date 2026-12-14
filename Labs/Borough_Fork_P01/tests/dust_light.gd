extends "res://tests/flight_check.gd"
func grab(tag):
	await ticks(5)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png(out+"recoil/light_"+tag+".png")
	var sum=0.
	for y in range(283,423,3):
		for x in range(550,730,3):
			sum+=img.get_pixel(x,y).get_luminance()
	return sum/2820.
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.set_physics_process(false)
	g.crowd.toggle()
	g.hud.get_parent().visible=false
	place(Vector3(0,0,81))
	var cam=Camera3D.new()
	g.add_child(cam)
	var center=Vector3(0,4,70)
	cam.position=center+Vector3(7.,3.,10.)
	cam.fov=61.
	cam.look_at(center)
	cam.make_current()
	g.scene_fx.emit_at(g,Vector3(0,2.,70.),Vector3.FORWARD,true)
	g.scene_fx.step(g,.85)
	var sunlit=await grab("sun")
	var panel=MeshInstance3D.new()
	panel.mesh=BoxMesh.new()
	panel.mesh.size=Vector3(26,1,26)
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	g.add_child(panel)
	panel.position=center+g.sun.global_basis.z*15.
	var shade=await grab("shadow")
	var lamp=OmniLight3D.new()
	g.add_child(lamp)
	lamp.position=center+Vector3(3,1,2)
	lamp.omni_range=10.
	lamp.light_energy=4.
	lamp.light_color=Color("ff9f52")
	var glow=await grab("lamp")
	check("sun versus shadow",sunlit>shade*1.1,[sunlit,shade])
	check("local lamp",glow>shade+.01,[shade,glow])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
