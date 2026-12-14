extends "res://tests/run.gd"
const Rules=preload("res://scripts/obstacles.gd")
func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",18)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(8)
	for p in g.props:
		if p.kind not in ["car","bus"]: continue
		var model=p.node.get_meta("crush_type")
		var hard=model in ["bus","van","truck"]
		check("policy "+model,p.rule.block==hard and (p.solid!=null)==hard and p.profile!=null and not p.profile.parts.is_empty() and p.max_hp==Rules.vehicle(model).hp,[p.origin,p.rule])
	check("lighter",Rules.classify("car","saloon",1.54,.4).block)
	check("high",Rules.classify("car","saloon",2.5,1.).block)
	check("unknown",Rules.classify("car","unknown",1.5,1.).block)
	check("bus absolute",Rules.classify("bus","bus",1.,2.).block)
	# Moving contacts use a fresh lane per case in mobile_bus.gd.
	await ticks(1)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
