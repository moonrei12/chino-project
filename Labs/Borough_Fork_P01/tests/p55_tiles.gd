extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	var polys=[]
	for node in g.get_children():
		if node.has_meta("walkway"):
			var points=node.get_child(0).shape.points
			var top=[]
			for p in points:
				if p.y>.08:top.append(p)
			polys.append(top)
	var old=preload("res://_qa/p55_prior/roadbed.gd").new()
	var updated=preload("res://scripts/roadbed.gd").new()
	for r in [old,updated]:
		r.fork_layout=true
		r.setup(g.roadbed.mat)
	var slots=old.key_for_slot.duplicate()
	var transforms=[]
	for i in slots.size():transforms.append(old.flat.get_instance_transform(i))
	var times=[[],[]]
	for n in 44:
		for side in [n%2,1-n%2]:
			var r=[old,updated][side]
			r.slot_for_key=slots.duplicate()
			r.key_for_slot=slots.duplicate()
			r.flat.visible_instance_count=slots.size()
			for i in transforms.size():r.flat.set_instance_transform(i,transforms[i])
			var start=Time.get_ticks_usec()
			for p in polys:r.exclude_under_paving(p)
			var elapsed=Time.get_ticks_usec()-start
			if n>=4:times[side].append(elapsed)
			if r.key_for_slot!=g.roadbed.key_for_slot or r.slot_for_key!=g.roadbed.slot_for_key:
				check("mapping",false)
				break
	for t in times:
		t.sort()
		print("exclusion us ",t.size()," runs median ",(t[19]+t[20])*.5," min ",t[0]," max ",t[-1])
	var count=g.roadbed.flat.visible_instance_count
	check("geometry",polys.size()==3 and count==1080 and old.flat.visible_instance_count==count and updated.flat.visible_instance_count==count)
	if not headless:
		var same=true
		for i in count:
			var t=g.roadbed.flat.get_instance_transform(i)
			if t!=old.flat.get_instance_transform(i) or t!=updated.flat.get_instance_transform(i):same=false
		check("visible_transforms",same and absf(g.roadbed.flat.get_instance_transform(0).origin.x)>0.,count)
	old.free()
	updated.free()
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
