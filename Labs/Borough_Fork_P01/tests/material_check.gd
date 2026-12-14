extends "res://tests/damage_check.gd"

func catalogue():
	var counts={}
	for p in g.props:
		if p.lane: continue
		var id=p.node.get_meta("catalog",p.kind)
		counts[id]=counts.get(id,0)+1
	for obj in g.get_children():
		if obj is PhysicsBody3D and obj.has_meta("catalog"):
			var id=obj.get_meta("catalog")
			counts[id]=counts.get(id,0)+1
	var f=FileAccess.open(out+"placed.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(counts,"  "))
	f.close()
	check("dividers",counts.get("Jersey",0)==1 and counts.get("Temporary_barrier",0)==7)
	check("registered",counts.keys().all(func(k):return g.matter.DB.data.items.has(k)),counts)

func prop_detail(id,eye,target):
	if headless: return
	var hidden=id in ["fracture","aggregate"]
	if hidden:
		g.tank.hide()
		await ticks(80)
	var camera=Camera3D.new()
	g.add_child(camera)
	camera.position=eye
	camera.look_at(target)
	camera.fov=42.
	camera.current=true
	await ticks(3)
	await snap(id)
	g.camera.current=true
	camera.queue_free()
	if hidden: g.tank.show()
	await ticks(2)

func run():
	set_meta("recorded_keys",{})
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(0)
	catalogue()
	var parcel=g.life.street_items.filter(func(p):return p.catalog=="Parcel")[0]
	var steel=g.life.street_items.filter(func(p):return p.mat=="Rail")[0]
	check("steel inert",not g.matter.ignite(g,steel))
	g.life.area(g,{"point":parcel.origin+Vector3.UP*.38,"dir":Vector3.FORWARD})
	await ticks(22)
	check("parcel folded burning",parcel.hit and parcel.node.scale.y<.13 and parcel.heat_time>0.,[parcel.node.scale,parcel.heat_time])
	await boot(5)
	var samples=g.life.street_items.filter(func(p):return p.get("demo",false))
	var wood=samples[0]
	var carton=samples[2]
	place(Vector3(0,0,35.))
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	g._set_night(true)
	await ticks(16)
	check("burn",g.matter.active_count>=4,g.matter.active_count)
	await snap("burn")
	await prop_detail("wood",Vector3(4,3.5,23),Vector3(0,.35,28))
	place(Vector3(0,0,34.),0.,10.)
	var least=1.
	key(KEY_W)
	for i in 95:
		await ticks(1)
		if i>=3: least=minf(least,g.measured/10.)
		if i==49: await snap("press")
	key(KEY_W,false)
	check("wood fragments",wood.split and not wood.node.visible and wood.pile.visible)
	check("fold",carton.hit and carton.node.scale.y<.12,carton.node.scale)
	check("glass ceramic",not samples[6].node.visible and not samples[9].node.visible)
	check("no snag",least>.99,least)
	await ticks(525)
	check("ash",carton.ash and wood.ash and not g.matter.ignite(g,wood) and g.matter.active_count==0,[carton.ash,wood.ash,g.matter.active_count])
	await boot(10)
	var tree=g.life.street_items.filter(func(p):return p.kind=="tree" and absf(p.origin.x)<1.)[0]
	check("tree catches",g.matter.ignite(g,tree))
	place(Vector3(0,0,29.),0.,3.)
	g.life.prop(g,tree,tree.max_hp,Vector3.FORWARD,4.)
	await ticks(101)
	key(KEY_W)
	await ticks(120)
	key(KEY_W,false)
	check("fallen trunk breaks",tree.split and tree.fall.landed,tree.node.visible)
	await boot(0)
	var paper=g.life.street_items.filter(func(p):return p.catalog=="Newspapers" and p.origin.x< -20.)[0]
	var other=g.life.street_items.filter(func(p):return p.catalog=="Delivery" and p.origin.x< -20.)[0]
	place(Vector3(-7,0,20),PI)
	await tap(KEY_F)
	key(KEY_A)
	await ticks(92)
	key(KEY_A,false)
	g.matter.ignite(g,paper)
	await ticks(96)
	check("indoor spread",g.on_foot and other.heat_time>0. and g.room_light.visible,[other.heat_time,g.foot.position])
	await snap("shop")
	var stock=g.life.street_items.filter(func(p):return p.mat=="Stock")[0]
	var front=stock.origin+Vector3(0,.72,1.05)
	g.life.area(g,{"point":front,"dir":Vector3.FORWARD})
	check("stock burns",stock.hit and stock.heat_time>0. and not stock.node.visible)
	var outside=g.life.street_items.filter(func(p):return p.catalog=="Delivery" and p.origin.x> -11. and p.origin.x< -9.)[0]
	check("market wall",not g.matter.reachable(g,outside,Vector3(-12,1,17),outside.origin+Vector3.UP*.26))
	await boot(4)
	var b=g.concrete.blocks[0]
	var c=g.concrete.blocks[1]
	place(Vector3(0,0,30),0.,4.)
	g._update_camera(1.)
	key(KEY_W)
	await ticks(57)
	key(KEY_W,false)
	key(KEY_SPACE)
	await ticks(118)
	key(KEY_SPACE,false)
	check("cracked",b.hp==1 and b.cracks.visible and b.body.collision_layer==g.concrete.DIVIDER and g.measured<.01 and b.vel.length()<.01,[b.hp,g.measured])
	await snap("crack")
	await prop_detail("fracture",b.node.position+Vector3(1.5,2.4,4.5),b.node.position+Vector3.UP*.53)
	place(Vector3(0,0,30),0.,10.)
	key(KEY_W)
	await ticks(61)
	check("breach",b.broken and g.concrete.pieces.generation>0 and b.body.collision_layer==0 and g.tank.position.z<25.,g.tank.position)
	await snap("rubble")
	await ticks(90)
	key(KEY_W,false)
	check("fixed",c.hp<3 and not c.broken and c.body.collision_layer==1 and g.tank.position.z>18. and g.measured<.01,[c.hp,g.tank.position])
	g.concrete.area(g,{"point":Vector3(0,1.7,15.65),"dir":Vector3.FORWARD})
	g.concrete.area(g,{"point":Vector3(0,1.7,15.65),"dir":Vector3.FORWARD})
	check("core after spall",c.hp==0 and c.body.collision_layer==1 and c.node.visible and not c.broken)
	await snap("pillar")
	await prop_detail("aggregate",Vector3(1.65,2.75,18.4),Vector3(0,1.58,15.))
	await prop_detail("chips",Vector3(3.25,2.8,26.43),Vector3(0,0,24.))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
