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
	var emits=[]
	var total_chips=0
	var lowest=100.
	var blocked=0
	var first=-1
	var dist=0.
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	await snap(tag+"_start")
	await ticks(28)
	if not visual:begin(tag+"_drive")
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
		var emitted=g.wren_chips.glass_count+g.wren_chips.trim_count
		if emitted>total_chips:
			total_chips=emitted
			if marked.size() not in emits:emits.append(marked.size())
		if visual and ((shots==0 and dist>6.74) or (shots==1 and dist>14.53) or (shots==2 and dist>15.29) or (shots==3 and dist>33.92)):
			await snap(tag+"_shards"+str(shots))
			shots+=1
		if dist>42.5:break
	key(KEY_W,false)
	if not visual:finish()
	print("CHIPS ",emits," ",g.wren_chips.glass_count," ",g.wren_chips.trim_count)
	check("spray all",emits.size()==5 and g.wren_chips.trim_count>0 and g.wren_chips.glass_count>0)
	print("PASSAGE ",marked," ",g.crush_count," ",dist," ",lowest," ",blocked)
	check("order",marked==[0,1,2,3,4])
	check("clear",blocked==0 and lowest>.05 and dist>42. and g.crush_count==5)
	for car in lineup:
		var p=car.profile
		print("CAR ",p.approach," ",p.peak," ",p.depth)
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
	for car in cars():check("fresh",car.profile.peak==0.)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)