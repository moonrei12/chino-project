extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	print("Fleet GPU ",RenderingServer.get_video_adapter_name()," ",root.size," ",RenderingServer.get_current_rendering_method())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(30)
	g.diagnostic=true
	g.crowd.toggle()
	await ticks(65)
	await snap("vehicles_start")
	await ticks(33)
	begin("vehicles_on")
	key(KEY_W)
	await ticks(302)
	key(KEY_W,false)
	finish()
	check("front climb",g.stance.top>.48 and g.crush_count==1 and g.coaches[0].p.profile.windscreen_broken,[g.stance.top,g.tank.position])
	for n in [31,32,30,33,34]:
		await boot(n)
		var c=g.coaches[0]
		var p=c.p
		var hit={"vehicle":p,"point":p.origin+Vector3.UP,"dir":Vector3.FORWARD}
		g.blast.apply(g,hit)
		if not p.destroyed: g.blast.apply(g,hit)
		await ticks(110)
		g.blast.apply(g,hit)
		print("KICK ",n," ",[p.bursts,p.scatter,c.slides])
		check("single flare",p.destroyed and p.bursts==1 and p.flare!=null and p.scatter>.1 and c.slides>0.)
	await boot(0)
	for p in g.crowd.parked:
		var q=PhysicsShapeQueryParameters3D.new()
		q.shape=BoxShape3D.new()
		q.shape.size=p.node.get_meta("size")*.99
		q.transform=Transform3D(p.node.basis,p.origin+Vector3.UP*p.profile.half.y)
		q.exclude=[p.profile.form.body.get_rid()]
		q.collision_mask=g.Shared.DRIVE|g.concrete.DIVIDER
		var hits=g.get_world_3d().direct_space_state.intersect_shape(q,2)
		check("parking "+str(p.node.name),hits.is_empty(),hits)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
