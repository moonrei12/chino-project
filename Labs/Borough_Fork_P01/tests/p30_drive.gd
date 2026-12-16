extends "res://tests/p22_drive.gd"

func run():
	var args=OS.get_cmdline_user_args()
	var tag=args[0]
	var movie="capture" in args
	var side="close" in args
	var offset="wren_offset" in args or "wren_mirror" in args
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var car=g.crowd.parked[1]
	var p=car.profile
	var n=car.node
	await ticks(115)
	var start=g.tank.position
	var prev=start
	var peak=0.
	var entry=-1
	var glass=-1
	var tail=-1
	var bank=0.
	var pitch=0.
	var low=100.
	var contact_speed=0.
	var distance=0.
	var back=0
	var stop=0
	var max_jump=0.
	var y=0.
	var crossed=-1
	var roll_sign=0.
	var file=FileAccess.open(out+tag+"_motion.csv",FileAccess.WRITE)
	file.store_line("tick,distance,actual_mps,lift,roll,pitch,push,fl,fr,al,ar,bl,br,rl,rr")
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	var eye=Camera3D.new()
	g.add_child(eye)
	if side:
		eye.position=n.to_global(Vector3(4.3,2.59,9.42))
		eye.look_at(n.to_global(Vector3(0,1.,-1.)))
		eye.fov=34.
		eye.current=true
	await ticks(28)
	if not movie:begin(tag+"_drive")
	var index=0
	var cache=[]
	key(KEY_W)
	for i in 550:
		await ticks(1)
		var pos=g.tank.position
		var forward=-g.tank.basis.z
		var v=(pos-prev).dot(forward)*60.
		distance=(pos-start).dot(forward)
		prev=pos
		var a=g.tank_mesh
		if i in [120,150,160,185,230,260,300]:
			print("STATE ",i," ",p.parts[0].get_instance_shader_parameter("ash_sites")," ",p.parts[0].get_instance_shader_parameter("failed_lenses")," ",n.rotation," ",p.depth)
		peak=maxf(peak,a.position.y)
		max_jump=maxf(max_jump,absf(a.position.y-y))
		y=a.position.y
		if absf(a.rotation.z)>bank:
			bank=absf(a.rotation.z)
			roll_sign=signf(a.rotation.z)
		pitch=maxf(pitch,absf(a.rotation.x))
		if p.peak>.001 and entry<0:
			entry=i
			contact_speed=v
		if p.windscreen_broken and glass<0:glass=i
		if maxf(p.depth[6],p.depth[7])>.19 and tail<0:tail=i
		if entry>=0 and distance<14.:
			low=minf(low,v)
			if v<.05:stop+=1
			if not g._clear(g.tank,g.hull_col,g.tank.transform):back+=1
		var row=PackedStringArray([i,distance,v,y,a.rotation.z,a.rotation.x,p.pushed])
		for d in p.depth:row.append(str(d))
		file.store_csv_line(row)
		if movie and i%2==0 and distance>1.:
			await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			img.resize(1280,720,Image.INTERPOLATE_BILINEAR)
			cache.append(img)
			index+=1
		if distance>15.9:
			crossed=i
			break
	key(KEY_W,false)
	file.close()
	if not movie:finish()
	print("PASSAGE ",[entry,glass,tail,crossed,contact_speed,low,stop,back,peak,rad_to_deg(bank)*roll_sign,rad_to_deg(pitch),p.pushed,max_jump,g.crush_count,p.depth,car.node.position])
	check("sequence",entry>0 and glass>entry and tail>glass and crossed>0)
	check("single",g.crush_count==1 and back==0 and stop==0 and p.peak>.95)
	if offset:
		check("tilt",bank>.111 and peak>.21)
		check("flank",absf(p.depth[4]-p.depth[5])>.30)
	if movie:
		print("FRAMES ",index)
		for i in index:
			if cache[i].save_jpg(out+tag+"_%03d.jpg"%i,.95)!=OK:failures+=1
		cache.clear()
	await ticks(8)
	eye.current=true
	eye.position=n.to_global(Vector3(5.2,3.5,6.8))
	eye.look_at(n.to_global(Vector3(0,.55,0)))
	eye.fov=29.
	await ticks(12)
	await snap(tag+"_result")
	eye.position=n.to_global(Vector3(-5.2,3.5,-6.8))
	eye.look_at(n.to_global(Vector3(0,.55,0)))
	await ticks(10)
	await snap(tag+"_other")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
