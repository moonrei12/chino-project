extends "res://tests/damage_check.gd"

func level(col):
	var pos=col.global_position
	pos.y=6.
	var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP*7.,32))
	return hit.position.y if not hit.is_empty() and hit.collider==col.get_parent() else -1.

func run():
	set_meta("recorded_keys",{})
	await boot(17)
	await ticks(10)
	var gear=g.suspension
	var prop=g.crowd.parked.filter(func(q):return q.node.get_meta("crush_type")=="saloon" and absf(q.origin.x)<.1)[0]
	var panels=prop.profile.form
	var before=panels.cols.map(level)
	var floor_count=gear.bodies.filter(func(b):return b.grounded).size()
	check("road contacts",floor_count>=36,floor_count)
	place(Vector3(0,0,29),0.,10.)
	var peak=0.
	var diff=0.
	var moving=10.
	key(KEY_W)
	for i in 190:
		await ticks(1)
		moving=minf(moving,g.measured) if i>3 else moving
		for b in gear.bodies:
			if b.on_car: peak=maxf(peak,b.travel)
		diff=maxf(diff,absf(gear.pads[0].travel-gear.pads[10].travel))
		if i==82: await snap("crossing")
	key(KEY_W,false)
	var wc=gear.wheels.filter(func(b):return b.touched).size()
	var pc=gear.pads.filter(func(b):return b.touched).size()
	var after=panels.cols.map(level)
	check("car contacts",wc==16 and pc==22 and peak>.1 and diff>.12 and moving>0.,[wc,pc,peak,diff,moving])
	check("panel ray",after.min()>.0 and after.min()<before.min()-.2,[before,after])
	await boot(18)
	place(Vector3(0,0,29))
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	g._set_night(true)
	await ticks(18)
	var bus=g.crowd.parked.filter(func(q):return q.node.get_meta("crush_type")=="bus")[0]
	var hit_z=g._predict().point.z
	g.pending_fire=true
	await ticks(2)
	check("shadow active",g.flash.visible and g.flash.shadow_enabled,g.flash.light_energy)
	await ticks(14)
	var z2=g._predict().point.z
	check("bus altered",hit_z>z2+.01 and g._predict().get("vehicle")==bus and bus.profile.form.cols.size()==16,[hit_z,z2])
	check("blast hp",g.life.hp<g.life.maximum,[g.life.hp,g.life.reason])
	await ticks(28)
	g.pending_fire=true
	await ticks(5)
	var lit=g.pulses.filter(func(p):return p.node.visible).size()
	check("multi",lit>=3 and bus.destroyed,lit)
	await snap("multi")
	await ticks(25)
	check("fade",not g.flash.visible and g.pulses.all(func(p):return not p.node.visible))
	var start=g.life.hp
	var fire=bus.flare.global_position
	place(Vector3(fire.x,0.,fire.z))
	await ticks(12)
	check("heat",g.life.hp<start and g.life.reason=="FIRE",[start,g.life.hp])
	for i in 8: g.pulse(Vector3(i,1,0))
	check("recycle",g.pulses.size()==6 and g.pulses.all(func(p):return p.node.visible and p.node.position.x>=2.))
	for kinds in [["tree"],["lamp"],["barricade","fence"]]:
		await boot(10)
		var items=g.life.street_items.filter(func(p):return p.kind in kinds and not p.hit and (kinds[0]!="barricade" or p.node.name.begins_with("Crowd_barrier")))
		check("street "+kinds[0],not items.is_empty(),items.size())
		if items.is_empty(): continue
		var item=items[0]
		g.life.prop(g,item,item.max_hp*.45,Vector3.FORWARD,4.)
		check("partial "+item.kind,item.hp>0 and item.hp<item.max_hp and not item.hit,item.hp)
		g.life.area(g,{"point":item.origin+Vector3.UP*1.2,"dir":Vector3.FORWARD})
		check("broken "+item.kind,item.hp==0. and item.hit,item.hp)
	await boot(17)
	place(Vector3(0,0,g.ROAD_Z-7.),PI,10.)
	g.life.hp=5.
	key(KEY_W)
	await ticks(48)
	g.pending_fire=true
	await ticks(6)
	check("disabled",g.life.disabled and g.life.reason=="IMPACT" and g.speed==0. and g.detonations==0,[g.life.hp,g.life.reason,g.tank.position])
	key(KEY_W,false)
	await snap("disabled")
	await reset()
	check("reset",not g.life.disabled and g.life.hp==g.life.maximum)
	if not headless:
		await boot(17)
		g._set_night(true)
		g.set_physics_process(false)
		g.set_process(false)
		g._fire()
		g.flash.light_energy=g.common.flash_energy
		g.flash.show()
		g.flash.shadow_enabled=false
		await ticks(7)
		await snap("shadow_off")
		g.flash.shadow_enabled=true
		await ticks(7)
		await snap("shadow_on")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(1 if failures else 0)
