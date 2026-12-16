extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var a=g.get_node("Apex")
	var e=a.get_node("Escape")
	await ticks(110)
	print("PLACES ",a.position," ",g.tank.position," ",g.view_panel.values)
	var hits=0
	var bad=0
	for o in g.find_children("*","VisualInstance3D",true,false):
		if o.layers&e.STONE:
			print("RECEIVER ",o.name)
			hits+=1
			if not String(o.name).begins_with("Arcade_Portland"):bad+=1
	check("stone",hits>0 and bad==0)
	check("masks",e.get_child_count()==8 and e.pier.cull_mask==e.STONE and e.get_child(1).cull_mask==g.roadbed.PAVING_RECEIVER)
	check("pose",g.tank.position.distance_to(a.to_global(Vector3(2.3,0.,10.6)))<.2)
	await snap(tag+"_day")
	e.hide()
	await ticks(8)
	await snap(tag+"_ground")
	e.show()
	await tap(KEY_V)
	await ticks(30)
	check("toggle_off",not e.visible and not e.enabled)
	await snap(tag+"_off")
	await tap(KEY_V)
	await ticks(30)
	check("toggle_on",e.visible and e.enabled)
	g._set_night(true)
	await ticks(105)
	await snap(tag+"_night")
	g._set_night(false)
	await ticks(100)
	var p=a.to_global(Vector3(-2.74,0.,5.83))
	g.roadbed.pattern_rng.seed=123
	check("scar",g.roadbed.dent(p) and g.roadbed.height_at(p)<-.1)
	var id=a.facade_ids[0]
	var f=g.facades.faces[id]
	a.break_pane(f.bays[0],2)
	await ticks(10)
	check("glass_only",is_instance_valid(e.pier) and e.pier.visible)
	g.facades.open(id,0,2.)
	await ticks(145)
	check("breach",not is_instance_valid(e.pier) and e.get_child_count()==7)
	e.show_marks(false)
	e.show_marks(true)
	await ticks(10)
	check("restore",not is_instance_valid(e.pier) and f.bays[0].depth>0.)
	await snap(tag+"_breach")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
