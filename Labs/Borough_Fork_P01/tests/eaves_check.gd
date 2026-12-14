extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(83)
	g.cover.enabled=false
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for node in g.get_children():
		if node is CanvasLayer:node.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var seen={}
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd") or n.hall:continue
		for m in n.get_children():
			if not m is MeshInstance3D or not m.name.ends_with("_Trim") or not m.name.begins_with("Row"):continue
			var idx=int(String(m.name).substr(3,1))
			if seen.has(idx):continue
			seen[idx]=true
			var y=10.6+2.15*(idx%3)
			var blocks=0
			var vertices=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				if abs(v.z-.082)<.002 and abs(abs(v.y-y+.94)-.155)<.002:blocks+=1
			print("row ",idx," box corners ",blocks)
			if not tag.ends_with("before"):check("no boxes",blocks==0)
			if idx%3==0:continue
			g.camera.fov=38.
			g.camera.global_position=m.to_global(Vector3(4.,y+4.8,9.1))
			g.camera.look_at(m.to_global(Vector3(0.,y-2.27,0.)))
			await ticks(24)
			await snap(tag+"_row"+str(idx))
	check("all variants",seen.size()==6,seen.keys())
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
