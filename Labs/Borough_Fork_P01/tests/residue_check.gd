extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("road600",false)
	await boot(false)
	g.crowd.toggle()
	place(Vector3(0,0,77.))
	g.view_panel.apply([13.,42.,52.,15.,0.,3.])
	g.hud.get_parent().visible=false
	var r=g.scene_fx.residue
	r.stone_rng.seed=2646
	g.roadbed.pattern_rng.seed=911
	await ticks(14)
	print("TURN ",Engine.get_process_frames())
	fire_click()
	await ticks(12)
	var origin:Vector3=r.last_source
	g.pointer_uv=Vector2(.05,.36)
	g.mouse_active=true
	await ticks(58)
	var diff:float=r.last_source.distance_to(g.guide.visual_tip.global_position)
	check("emitter",diff<.05 and origin.distance_to(r.last_source)>.85 and r.smoke.size()>20,[diff,origin.distance_to(r.last_source),r.smoke.size()])
	g.mouse_active=false
	await snap("tail")
	await ticks(190)
	check("tail faded",r.trail.visible_instance_count==0)
	g.scene_fx.clear()
	g.view_panel.apply([14.,42.,61.,10.,0.,5.])
	await ticks(22)
	var pts=[Vector3(-3,0,73),Vector3(2,0,70),Vector3(-2,0,67)]
	print("SCATTER ",Engine.get_process_frames())
	for p in pts:
		check("road",g.roadbed.dent(p))
		r.scatter(g.roadbed,p)
		await ticks(7)
	await ticks(18)
	await snap("stones_up")
	await ticks(155)
	await snap("stones_down")
	check("settled",r.peak_y>3 and r.flying.is_empty() and r.stored==96,[r.peak_y,r.stored])
	if not headless:
		var close=0
		var far=0
		var max_err=0.
		for i in r.stored:
			var pose:Transform3D=r.stone.get_instance_transform(i)
			var p=pose.origin
			if p.distance_to(pts[int(i/32)])>3.:far+=1
			if p.distance_to(pts[int(i/32)])<2.55:close+=1
			max_err=maxf(max_err,absf(p.y-g.roadbed.height_at(p)-pose.basis.y.length()*.07))
		check("distribution",far>10 and close>10 and max_err<.005,[far,close,max_err])
	# Edit the ground beneath a settled piece, then beneath a moving group.
	var under:Vector3=r.resting[0].origin
	under.y=0.
	g.roadbed.dent(under)
	r.scatter(g.roadbed,under)
	var under2:Vector3=r.resting[96].origin
	under2.y=0.
	g.roadbed.dent(under2)
	r.scatter(g.roadbed,under2)
	await ticks(161)
	for slot in [0,96]:
		var pose:Transform3D=r.resting[slot] if headless else r.stone.get_instance_transform(slot)
		var error=absf(pose.origin.y-g.roadbed.height_at(pose.origin)-pose.basis.y.length()*.07)
		check("overlap "+str(slot),error<.005,error)
	for i in 32:r.scatter(g.roadbed,Vector3(2,0,65))
	check("bounded",r.stored==768 and r.high_water==128 and r.flying.size()==4,[r.stored,r.high_water])
	await ticks(175)
	check("sleep",r.flying.is_empty() and r.stone.visible_instance_count==768)
	g.scene_fx.clear()
	check("reset",r.stone.visible_instance_count==0 and r.flying.is_empty() and r.smoke.is_empty())
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
