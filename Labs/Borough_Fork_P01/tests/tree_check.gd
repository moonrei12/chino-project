extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",10)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(5)
	g.crowd.toggle()
	var tree
	for p in g.props:
		if p.kind=="tree" and absf(p.origin.x)<1.: tree=p
	place(Vector3(0,0,36),0,10.)
	key(KEY_W)
	var low=1.
	var first=0.
	var peak=0.
	var hit_tick=0
	var land_tick=0
	var root_error=0.
	var history=FileAccess.open(out+"tree_fall.csv",FileAccess.WRITE)
	history.store_line("tick,angle,angular_speed,travel_mps")
	for i in 240:
		await physics_frame
		low=minf(low,g.measured/10.)
		if not tree.hit: continue
		var f=tree.fall
		if hit_tick==0:
			hit_tick=i
			first=f.omega
		if f.landed and land_tick==0: land_tick=i
		peak=maxf(peak,f.omega)
		root_error=maxf(root_error,tree.node.position.distance_to(tree.origin))
		history.store_csv_line(PackedStringArray([i,f.theta,f.omega,g.measured]))
	key(KEY_W,false)
	history.close()
	check("nonblocking tree",low>.999 and hit_tick>0,[low,hit_tick,land_tick])
	check("accelerates and settles",peak>first*1.25 and land_tick>hit_tick+15 and tree.fall.rest and tree.fall.bounce>=2 and root_error<.00001 and tree.node.basis.y.z<-.8,[first,peak,tree.fall.bounce,root_error])
	check("released",g.falling_trees.is_empty())
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
