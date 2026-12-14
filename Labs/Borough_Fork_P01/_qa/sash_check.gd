extends "res://tests/run.gd"
func grab():
	await ticks(7)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var f=g.facades.faces[a.facade_ids[1]]
	var centre=f.bays[4].at-f.n*6.65
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),centre)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	for k in [3,4,5,6,7]:g.facades.open(a.facade_ids[1],k,1.92)
	for k in [3,4,5,6]:a.shock_window(f,k,k%2==0)
	await ticks(123)
	g.set_process(false)
	g.set_physics_process(false)
	var left=a.find_child("Fenestration_Wood",true,false)
	var attic=a.find_child("Dormer_Wood",true,false)
	print("VIEW ",g.view_panel.values," ",root.size," WOOD ",left," ",attic)
	if not left or not attic:
		quit(1)
		return
	var original=left.material_override
	var rect=Rect2i(0,0,1920,1080)
	var center=g.camera.unproject_position(f.bays[4].at+Vector3.UP*5.93)
	print("CENTER ",center," GLOW ",original.get_shader_parameter("glow"))
	rect=rect.intersection(Rect2i(Vector2i(center)-Vector2i(624,360),Vector2i(1248,720)))
	var images=[]
	var temp=original.duplicate()
	for phase in ["current","no_glow","paint"]:
		if phase=="no_glow":
			temp.set_shader_parameter("glow",0.)
			left.material_override=temp
			attic.material_override=temp
		if phase=="paint":
			var shader=Shader.new()
			shader.code=original.shader.code.replace("vec3 paint=COLOR.rgb;","vec3 paint=COLOR.rgb*.75;")
			temp.shader=shader
			temp.set_shader_parameter("weather",original.get_shader_parameter("weather"))
			temp.set_shader_parameter("glow",0.)
			temp.set_shader_parameter("breached",a.mask)
		var frame=await grab()
		images.append(frame)
		frame.get_region(rect).save_png(out+"sash_"+phase+".png")
	for part in [left,attic]:
		var m=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.albedo_color=Color(1.,0.,1.) if part==left else Color(0.,1.,1.)
		part.material_override=m
	var mask=await grab()
	var total=[0,0]
	var vals=[[0.,0.,0.],[0.,0.,0.]]
	for j in range(rect.position.y,rect.end.y):
		for i in range(rect.position.x,rect.end.x):
			var c=mask.get_pixel(i,j)
			var set_id=-1
			if c.b>.6 and c.g<.15 and c.r>.6:set_id=0
			if c.b>.6 and c.g>.6 and c.r<.15:set_id=1
			if set_id<0:continue
			total[set_id]+=1
			for k in 3:vals[set_id][k]+=images[k].get_pixel(i,j).get_luminance()*255.
	for idx in 2:
		for k in 3:vals[idx][k]/=maxi(total[idx],1)
		print("RESULT ",idx," count ",total[idx]," levels ",vals[idx])
	left.material_override=original
	attic.material_override=original
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	quit(0)