extends "res://tests/p22_drive.gd"
func run():
	var args=OS.get_cmdline_user_args()
	var tag=args[0]
	var movie="movie" in args
	var wall="wren_wall" in args
	var pin_at=-1
	var retained=0.
	var base="base" in args
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(100)
	var car
	for p in g.crowd.parked:
		if p.profile.wren:car=p
	var c=g.coaches[car.actor_id]
	var m=car.profile.panel_motion
	if not base and "force" in args:m.set("rolls",Vector2(.08,.12))
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," camera ",g.view_panel.values)
	var cam=Camera3D.new()
	g.add_child(cam)
	if "gentle" in args:
		g.tank.position=car.node.global_position+g.tank.basis.z*5.45
		g.tank.position.y=0.
		g.tank.reset_physics_interpolation()
	var start=g.tank.position
	var first=-1
	var count=0
	var max_overlap=0
	var axis=car.node.to_local(start).x
	var prev=start
	var minimum=100.
	if not headless:await snap(tag+"_start")
	if movie:
		cam.current=true
		cam.fov=39.
	await ticks(12)
	if not movie:begin(tag+"_drive")
	key(KEY_W)
	for i in 740:
		await ticks(1)
		if first<0 and c.events>0:
			first=i
			if "gentle" in args:
				print("LOW SHOCK ",c.side_shock," GOAL ",m.goal)
				# First observation includes the continuous push step of up to .23 m/s.
				var delta=m.goal.length()-.061*c.side_shock
				check("mild impact and first push",c.side_shock>0. and c.side_shock<3. and delta>=-.00001 and delta<=.23/Engine.physics_ticks_per_second+.00001,delta)
		var t=i-first if first>=0 else -1
		if not g._clear(g.tank,g.hull_col,g.tank.transform):max_overlap+=1
		var v=prev.distance_to(g.tank.position)*60.
		prev=g.tank.position
		if t>=0 and t<76:minimum=minf(minimum,v)
		if t in [0,3,6,12,24,45,72,105,144,200]:
			print("MOTION ",t," impact ",c.impact_speed," car ",c.velocity," slide ",c.slides," actual ",v," drive ",g.speed," events ",c.events," pressure ",c.pressure)
		if movie:
			cam.position=car.node.to_global(Vector3(signf(axis)*5.7,4.25,-6.7))
			cam.look_at(car.node.global_position+Vector3.UP*.68)
			if i%3==0 and ((t<0 and start.distance_to(prev)>5.8) or (t>=0 and t<203)):
				await snap(tag+"_f%03d"%count)
				count+=1
		if wall:
			if c.pinned_time>0. and pin_at<0:
				pin_at=t
				print("WALL ",c.pin_wall," ",c.slides," ",t)
			if t==175:
				if not headless:await snap(tag+"_pinned")
				retained=c.pinned_depth
				key(KEY_W,false)
				key(KEY_S)
			if t==400:break
			continue
		if t==76:
			key(KEY_W,false)
			key(KEY_SPACE)
		if t==139:
			key(KEY_SPACE,false)
			key(KEY_S)
		if t==420:break
	key(KEY_S,false)
	if not movie:finish()
	check("side push",first>0 and ((minimum>.12 and c.events==1) or wall) and not car.hit and c.slides>.5 and max_overlap==0,[minimum,max_overlap,c.slides,c.events])
	print("RESULT ",first," slides ",c.slides," min ",minimum," overlaps ",max_overlap," events ",c.events," pressure ",c.pressure)
	if not base:
		var damage=m.get("flank")
		print("PANEL ",damage," hood ",m.get("hood_angle")," boot ",m.angles.y," rolls ",m.get("rolls"))
		if wall:
			print("PIN ",c.pinned_time," depth ",retained," final ",c.pinned_depth," car ",car.origin)
			check("pin and release",pin_at>=0 and retained>.60 and damage.x>.32 and damage.y>.27 and absf(c.pinned_depth-retained)<.02 and not c.pressure)
		else:check("correct side",damage[int(axis>0.)]>.12 and damage[int(axis<=0.)]==0.)
		if "force" in args:check("lids",m.get("hood_angle")>.3 and m.angles.y>.3)
	if not headless:
		cam.current=false
		g.camera.current=true
		await ticks(6)
		await snap(tag+"_game")
		if "force" in args and m.bay:
			check("mapped bay",m.bay.is_visible_in_tree())
			print("BAY tris ",m.bay.mesh.surface_get_array_index_len(0)/3)
			m.bay.set_instance_shader_parameter("flat_preview",true)
			await ticks(5)
			await snap(tag+"_flat_game")
			m.bay.set_instance_shader_parameter("flat_preview",false)
		cam.current=true
		for n in [0,1]:
			cam.position=car.node.to_global(Vector3(signf(axis)*4.65,3.42,-4.36 if n==0 else 4.36))
			cam.look_at(car.node.global_position+Vector3.UP*.8)
			cam.fov=39.
			await ticks(9)
			await snap(tag+"_dent"+str(n))
			if n==0 and "force" in args and m.bay:
				m.bay.set_instance_shader_parameter("flat_preview",true)
				await ticks(5)
				await snap(tag+"_flat")
				m.bay.set_instance_shader_parameter("flat_preview",false)
	key(KEY_SPACE)
	await ticks(215)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
