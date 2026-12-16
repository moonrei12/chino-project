extends "res://tests/p14_clock.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(100)
	var cars=[]
	var total=0
	for p in g.props:
		if p.kind in ["car","bus"]:
			cars.append(p)
			if p.node.has_meta("wren"):total+=1
	check("car count",cars.size()==19 and total==17)
	var overlap=0
	for i in cars.size():
		var p=cars[i]
		for j in i:
			var q=cars[j]
			var separated=false
			for axis in [p.node.basis.x,p.node.basis.z,q.node.basis.x,q.node.basis.z]:
				var gap=absf((q.origin-p.origin).dot(axis))
				for obj in [p,q]:
					gap-=obj.width*absf(axis.dot(obj.node.basis.x))+obj.length*absf(axis.dot(obj.node.basis.z))
				if gap>.05:separated=true
			if not separated:
				print("PAIR ",i," ",j," ",p.origin,q.origin)
				overlap+=1
	check("vehicle spacing",overlap==0,overlap)
	check("spawn",g._clear(g.tank,g.hull_col,g.tank.transform))
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	if not headless:await snap(tag+"_start")
	await ticks(15)
	if not headless:begin(tag+"_drive")
	var start=g.tank.position
	var prev=start
	var dist=0.
	var stuck=0
	var touches=0
	var first=-1
	var lowest=100.
	key(KEY_W)
	for i in 840:
		await ticks(1)
		var pos=g.tank.position
		var speed=(pos-prev).length()*60.
		prev=pos
		dist=(pos-start).dot(-g.tank.basis.z)
		for p in cars:
			if p.profile.wren and p.profile.peak>.001 and first<0:first=i
		if first>=0:
			lowest=minf(lowest,speed)
			if speed<.03:stuck+=1
		if dist>32.:break
	key(KEY_W,false)
	if not headless:finish()
	for p in cars:
		if p.profile.wren and p.profile.peak>.001:touches+=1
	print("PASSAGE ",dist," contacts ",touches," first ",first," minimum ",lowest," stopped ",stuck)
	check("approach",dist>=32. and touches>0 and stuck==0)
	key(KEY_SPACE)
	await ticks(20)
	if not headless:await snap(tag+"_fork")
	await ticks(185)
	key(KEY_SPACE,false)
	for bearing in [g.WEST,g.EAST]:
		key(KEY_R)
		await scene_changed
		key(KEY_R,false)
		g=current_scene
		await ticks(15)
		check("reset",g.props.size()==19 and g.crush_count==0)
		g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(bearing)),g.point(0,-3.,bearing))
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(18)
		check("arm start",g._clear(g.tank,g.hull_col,g.tank.transform))
		start=g.tank.position
		key(KEY_W)
		for tick in 450:
			await ticks(1)
			if start.distance_to(g.tank.position)>12.:break
		key(KEY_W,false)
		check("arm travel",start.distance_to(g.tank.position)>12.,bearing)
		if not headless:await snap(tag+("_west" if bearing==g.WEST else "_east"))
		key(KEY_SPACE)
		await ticks(200)
		key(KEY_SPACE,false)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
