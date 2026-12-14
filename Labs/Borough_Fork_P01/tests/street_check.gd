extends "res://tests/flight_check.gd"

func tally():
	var audit={}
	for p in g.props:
		var id=p.node.get_meta("catalog",p.kind)
		var kind=p.get("catalog",id)
		var entry=audit.get_or_add(kind,{"kg":p.get("mass_kg",0.),"count":0,"mode":p.spec.mode if p.has("spec") else "vehicle"})
		entry.count+=1
	for bit in g.bits.items:
		var entry=audit.get_or_add(bit.id,{"kg":bit.kg,"count":0,"mode":"surface" if bit.fixed else "loose"})
		entry.count+=1
	check("every prop mass",audit.values().all(func(x):return x.kg>0.),[audit.size(),g.props.size(),g.bits.items.size()])
	check("no fallback",g.life.street_items.all(func(p):return p.catalog==p.node.get_meta("catalog",p.kind)))
	var f=FileAccess.open(out+"street_inventory.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(audit,"  "))
	f.close()

func trials(area:bool):
	await boot(false)
	g.set_physics_process(false)
	var tested={}
	var missing=[]
	for p in g.life.street_items:
		if p.lane or p.has("heavy_id") or p.mat=="Stock" or tested.has(p.catalog):continue
		if area:
			g.life.area(g,{"point":p.origin+Vector3.UP*.4,"dir":Vector3.FORWARD})
		else:
			g.tank.position=p.origin
			g._touch_props(p.origin+Vector3.BACK*.1,Vector3.FORWARD*.1,0.,0.)
		tested[p.catalog]=p.hit
		if not p.hit:missing.append(p.catalog)
	check("prop groups "+str(area),missing.is_empty(),[tested.size(),missing])
	var bits={}
	var failed=[]
	for bit in g.bits.items:
		if bits.has(bit.id):continue
		if area:g.bits.area(g,{"point":bit.at+Vector3.UP*.33,"dir":Vector3.FORWARD})
		else:g.bits.sweep(g,bit.at,Vector3.FORWARD*.1,0.)
		bits[bit.id]=bit.hit
		if not bit.hit:failed.append(bit.id)
	check("loose groups "+str(area),failed.is_empty() and bits.size()==9,[bits.size(),failed])
	for i in 190:
		g._step_props(1./60.)
		g.bits.step(1./60.)
		g.matter.step(g,1./60.)
		g._step_fragments(1./60.)
	check("sleep",g.bits.active.is_empty() and g.active_props.is_empty(),[g.bits.active.size(),g.active_props.size()])
	check("finite",g.life.street_items.all(func(p):return p.node.transform.is_finite()))
	if not headless:
		g.tank.position=Vector3(-6.,0.,23.)
		g._update_camera(1.)
		await snap("street_damage"+str(area))

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	tally()
	await trials(false)
	await trials(true)
	set_meta("lab_course",10)
	await boot(false)
	place(Vector3(0.,0.,36.),0.,10.)
	var tree=g.life.street_items.filter(func(x):return x.kind=="tree" and absf(x.origin.x)<1.)[0]
	key(KEY_W)
	var least=1.
	for i in 122:
		await ticks(1)
		if i>3:least=minf(least,g.measured/10.)
	key(KEY_W,false)
	check("full speed wood",tree.split and tree.run_over and least>.99,[tree.hit,tree.split,least])
	await snap("street_trunk")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)