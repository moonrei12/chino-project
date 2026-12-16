extends "res://tests/p22_drive.gd"

func cars():
	var lineup=[]
	for p in g.crowd.parked:
		if p.node.has_meta("wren"):lineup.append(p)
	return lineup

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(115)
	var lineup=cars()
	check("five cars",lineup.size()==5)
	var start=g.tank.position
	var prev=start
	var forward=-g.tank.basis.z
	var marked=[]
	var visual="visual" in OS.get_cmdline_user_args()
	var shots=0
	var movie="movie" in OS.get_cmdline_user_args()
	var movie_eye=Camera3D.new()
	g.add_child(movie_eye)
	var frame=0
	var contact_samples=0
	var seen_door=false
	var seen_tail=false
	var seen_fold=false
	var emits=[]
	var total_chips=0
	var lowest=100.
	var blocked=0
	var first=-1
	var dist=0.
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	await snap(tag+"_start")
	await ticks(28)
	if not visual and not movie:begin(tag+"_drive")
	key(KEY_W)
	for i in 1600:
		await ticks(1)
		var pos=g.tank.position
		dist=(pos-start).dot(forward)
		var measured=(pos-prev).dot(forward)*60.
		prev=pos
		for j in lineup.size():
			if lineup[j].profile.peak>.01 and j not in marked:
				if first<0:first=i
				marked.append(j)
				print("TOUCH ",j+1," ",i," ",dist," ",measured)
		if first>=0:
			lowest=minf(lowest,measured)
			if not g._clear(g.tank,g.hull_col,g.tank.transform):blocked+=1
		if not lineup[0].profile.panel_motion.runs.is_empty():
			var path=lineup[0].profile.panel_motion
			if path.depression(Vector3(0,0,-1.5))>.5 and path.depression(Vector3(0,0,1.5))==0:contact_samples+=1
		var emitted=g.wren_chips.glass_count+g.wren_chips.trim_count
		if emitted>total_chips:
			total_chips=emitted
			if marked.size() not in emits:emits.append(marked.size())
		if movie and i%3==0 and dist>3.65 and dist<18.7:
			var first_car=dist<10.5
			var car=lineup[0 if first_car else 1]
			var target=car.node.global_position
			var sign_x=1. if first_car else -1.
			movie_eye.position=car.node.to_global(Vector3(sign_x*5.6,4.6,5.6))
			movie_eye.look_at(target+Vector3.UP*.62)
			movie_eye.fov=41.
			movie_eye.current=true
			await RenderingServer.frame_post_draw
			var image=root.get_texture().get_image()
			image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
			image.save_jpg(out+tag+"_seq_%03d.jpg"%frame,.94)
			frame+=1
		if visual:
			var door=lineup[0].profile.panel_motion
			var boot=lineup[1].profile.panel_motion
			if not seen_door and door.angles.x>.68:
				await snap(tag+"_door")
				seen_door=true
			if not seen_tail and boot.angles.y>.85:
				await snap(tag+"_boot")
				seen_tail=true
			if not seen_fold and boot.folded and boot.angles.y<.16:
				await snap(tag+"_fold")
				seen_fold=true
		if visual and ((shots==0 and dist>6.74) or (shots==1 and dist>14.53) or (shots==2 and dist>15.29) or (shots==3 and dist>33.92)):
			await snap(tag+"_shards"+str(shots))
			shots+=1
		if dist>42.5:break
	key(KEY_W,false)
	movie_eye.current=false
	g.camera.current=true
	if not visual and not movie:finish()
	check("progressive contact",contact_samples>0,contact_samples)
	print("CHIPS ",emits," ",g.wren_chips.glass_count," ",g.wren_chips.trim_count)
	check("spray all",emits.size()==5 and g.wren_chips.trim_count>0 and g.wren_chips.glass_count>0)
	print("PASSAGE ",marked," ",g.crush_count," ",dist," ",lowest," ",blocked)
	check("order",marked==[0,1,2,3,4])
	check("clear",blocked==0 and lowest>.05 and dist>42. and g.crush_count==5)
	for car in lineup:
		var p=car.profile
		var m=p.panel_motion
		print("P33 drag=",m.drag," car=",lineup.find(car)," runs=",m.runs," extent=",m.starts,"/",m.ends," max=",m.maximum," final=",m.angles," latch=",m.latch," folded=",m.folded," peak=",p.peak)
		if car==lineup[0] or car==lineup[2]:
			check("metal skid",m.drag.x>.01 and m.drag.x<=1.)
			check("side",m.maximum.x>.68 and m.runs.size()>0 and m.depression(Vector3.ZERO)>.54)
		if car==lineup[1]:
			check("boot",m.maximum.y>.76 and m.folded and m.angles.y<.08)
			check("centre spared",m.runs.is_empty() and m.drag==Vector3.ZERO)
		if car==lineup[4]:check("diagonal",m.runs.size()>0)
		check("permanent crush",p.peak>.83 and p.windscreen_broken)
	await snap(tag+"_exit")
	var eye=Camera3D.new()
	g.add_child(eye)
	var target=lineup[1].node.global_position
	eye.position=target+Vector3(2.,8.,3.)
	eye.look_at(target)
	eye.fov=24.
	eye.current=true
	await ticks(15)
	await snap(tag+"_roof")
	for j in [0,2,4]:
		var at=lineup[j].node
		eye.position=at.to_global(Vector3(.52,7.4,-3.66))
		eye.look_at(at.global_position+Vector3.UP*.38)
		eye.fov=33.
		await ticks(7)
		await snap(tag+"_print"+str(j))
	eye.position=lineup[0].node.to_global(Vector3(4.2,2.35,3.83))
	eye.look_at(lineup[0].node.global_position+Vector3.UP*.38)
	eye.fov=42.
	await ticks(7)
	await snap(tag+"_open")
	eye.position=lineup[0].node.to_global(Vector3(-2.3,6.3,-3.1))
	eye.look_at(lineup[0].node.global_position+Vector3.UP*.33)
	eye.fov=36.
	g._set_night(true)
	await ticks(28)
	await snap(tag+"_night")
	g._set_night(false)
	eye.position=lineup[0].node.to_global(Vector3(-3.1,3.4,-4.38))
	eye.look_at(lineup[0].node.global_position+Vector3.UP*.32)
	eye.fov=37.
	await ticks(12)
	await snap(tag+"_detail")
	eye.position=lineup[1].node.to_global(Vector3(4.3,1.39,.6))
	eye.look_at(target+Vector3.UP*.32)
	eye.fov=36.
	await ticks(10)
	await snap(tag+"_wheel")
	for car in [lineup[0],lineup[1]]:
		var body=car.node.get_node("Wren_Body")
		var mesh=body.mesh
		var a=mesh.surface_get_arrays(0)
		var modes=mesh.surface_get_blend_shape_arrays(0)
		var top=[0.,0.,0.,0.]
		var bottom=[10.,10.,10.,10.]
		for j in a[0].size():
			if a[5][j].y<.5:continue
			var v=a[0][j]
			var idx=int(v.x>0.)+2*int(v.z>0.)
			for k in 16:v+=modes[k][0][j]*body.get_blend_shape_value(k)
			top[idx]=maxf(top[idx],v.y)
			bottom[idx]=minf(bottom[idx],v.y)
		print("WHEELS ",top," ",bottom)
		check("tyres",bottom.min()>-.002 and top.min()<.4 and (top.max()>.56 if car==lineup[0] else top.max()<.41))
	key(KEY_R)
	await scene_changed
	key(KEY_R,false)
	g=current_scene
	await ticks(15)
	check("reset",cars().size()==5 and g.crush_count==0 and start.distance_to(g.tank.position)<.1)
	for car in cars():check("fresh",car.profile.peak==0. and car.profile.panel_motion.runs.is_empty() and car.profile.panel_motion.angles==Vector2.ZERO and car.profile.panel_motion.drag==Vector3.ZERO)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
