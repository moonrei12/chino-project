extends "res://tests/damage_check.gd"

func run():
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(0)
	g.common.prop_spread=false
	g._set_night(true)
	place(Vector3(0,0,30))
	var fixtures=[]
	for i in 40:
		var p=preload("res://scripts/prop_models.gd").make(g,"FruitCrate",Vector3((i%8-3.5)*1.46,.01,27.-(i/8)*1.28),i*.32)
		fixtures.append(p)
	g.kit.flush()
	await ticks(96)
	for label in ["idle","fire","saturated"]:
		if label=="fire":
			for i in 12: g.matter.ignite(g,fixtures[i])
		if label=="saturated":
			for p in fixtures: g.matter.ignite(g,p)
		await ticks(30)
		var lights=g.matter.lights.filter(func(l):return l.visible).size()
		var count=g.matter.fires.size()
		check(label, count=={"idle":0,"fire":12,"saturated":32}[label] and g.matter.active_count==mini(12,count) and lights==mini(count,2),[count,g.matter.active_count,lights])
		await snap(label)
		begin("prop_"+label+"_stress")
		await ticks(164)
		finish()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
