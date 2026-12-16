extends "res://tests/p14_clock.gd"

func pair(c,label,offset):
	var node=c.p.node
	var van=label=="van"
	var m=node.get_node("Shell").material_override
	var key_name="white_coat_scale" if van else "cab_coat_scale"
	var factor=m.get_shader_parameter(key_name)
	var mats=[m]
	if van:mats.append(node.get_node("Bonnet").material_override)
	for mat in mats:
		check(label+" coat",is_equal_approx(mat.get_shader_parameter(key_name),.30 if van else .70))
		check("texture",is_equal_approx(mat.get_shader_parameter("white_map_tint").r,.98))
	if not van:check("cargo",is_equal_approx(m.get_shader_parameter("white_coat_scale"),.50))
	for part in ["Windows","LampGlass","Tyres"]:
		var other=node.get_node(part).material_override
		check(part+" independent",other!=m and other.get_shader_parameter(key_name)!=factor)
	g.tank.position=node.position+offset.rotated(Vector3.UP,deg_to_rad(g.APPROACH))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	for prior in [true,false]:
		for mat in mats:mat.set_shader_parameter(key_name,1. if prior else factor)
		await ticks(38)
		var tag="p44_"+label+("_before" if prior else "_after")
		await snap(tag)
		var roof=Vector3(0,2.53,.72) if van else Vector3(0,2.64,-2.54)
		var at=Vector2i(g.camera.unproject_position(node.to_global(roof)))
		var img=root.get_texture().get_image()
		var clipped=0
		var high=0.
		var avg=0.
		var half_h=37 if van else 16
		for j in range(-half_h,half_h):
			for i in range(-25,25):
				var y=img.get_pixelv(at+Vector2i(i,j)).get_luminance()
				high=maxf(high,y)
				avg+=y
				if y>.97:clipped+=1
		print(tag," center ",at," mean ",avg/(half_h*100)," peak ",high," bright ",clipped)
func run():
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(75)
	var start=g.tank.transform
	var truck
	var van
	for c in g.coaches:
		var k=c.p.node.get_meta("crush_type")
		if k=="truck" and not truck:truck=c
		if k=="van" and not van:van=c
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," camera ",g.view_panel.values," scale ",root.scaling_3d_scale)
	await pair(van,"van",Vector3(4.3,0.,.7))
	await pair(truck,"truck",Vector3(5.85,0.,2.7))
	g.tank.transform=start
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(50)
	begin("p44_street")
	key(KEY_W)
	await ticks(310)
	key(KEY_W,false)
	finish()
	key(KEY_SPACE)
	await ticks(42)
	await snap("p44_street")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
