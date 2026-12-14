extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.set_physics_process(false)
	g.crowd.toggle()
	var dark=[]
	var count=0
	var watch=[]
	var unregistered=[]
	for n in get_nodes_in_group("street_props"):
		if not g.props.any(func(p):return p.node==n):unregistered.append(n.name)
	check("all street props registered",unregistered.is_empty(),unregistered)
	for p in g.life.street_items:
		if p.lane or p.has("heavy_id") or p.mat=="Stock":continue
		watch.append([p,p.node.global_transform])
		if p.hit:continue
		g.tank.position=p.origin
		g.measured=6.
		g._touch_props(p.origin+Vector3.BACK*.10,Vector3.FORWARD*.1,0.,0.)
	for i in 78:
		g._step_props(1./60.)
		g.matter.step(g,1./60.)
		g._step_fragments(1./60.)
	for item in watch:
		var p=item[0]
		count+=1
		if not p.hit or (p.node.visible and not p.split and p.node.global_transform.is_equal_approx(item[1]) and not p.has("fall")):dark.append([p.node.name,p.catalog,p.origin,p.hit,p.spec.mode])
	check("actual object responses",dark.is_empty(),[count,dark])
	var bits=[]
	for f in g.bits.items:
		if f.hit:continue
		g.tank.position=f.at
		g.bits.sweep(g,f.at,Vector3.FORWARD*.1,0.)
	for f in g.bits.items:
		if not f.hit:bits.append(f.id)
	check("surface and loose instances",bits.is_empty(),[g.bits.items.size(),bits.size(),bits.slice(0,3)])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
