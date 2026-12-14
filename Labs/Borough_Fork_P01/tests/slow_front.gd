extends "res://tests/run.gd"
func run():
	var capture=not headless
	for side in ([0,1,2] if headless else [1]):
		if has_meta("recorded_keys"):remove_meta("recorded_keys")
		change_scene_to_file("res://fork.tscn")
		await scene_changed
		g=current_scene
		var keys={}
		set_meta("recorded_keys",keys)
		g.mouse_active=false
		var a=g.get_node("Apex")
		var id=a.facade_ids[side]
		var f=g.facades.faces[id]
		var bay=f.bays[[0,5,3][side]]
		var bit=1<<bay.slot
		var b=bay.body
		check("glance",not g.facades.impact(b,f.t*1.2+f.n*.12,-f.n) and not g.facades.pressing and a.cracked==0)
		g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),bay.at-f.n*(g.common.half_size().y+.115))
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(12)
		check("start",g._clear(g.tank,g.hull_col,g.tank.transform))
		keys[KEY_W]=true
		var speed=0.
		for i in 130:
			await physics_frame
			speed=maxf(speed,g.measured)
			if (a.cracked&bit)!=0:break
		check("slow_glass_"+str(side),speed<1.8 and a.cracked&bit and a.shattered==0 and a.mask==0,[speed,g.facades.pressure_s,a.cracked,bit])
		keys.clear()
		keys[KEY_SPACE]=true
		await ticks(68)
		check("brake_preserves",a.mask==0 and a.shattered==0)
		keys.clear()
		await ticks(63)
		check("idle_preserves",a.mask==0 and a.shattered==0)
		if capture and side==1:await snap("slow_crack")
		keys[KEY_W]=true
		await ticks(30)
		check("glass_before_wall",a.shattered&bit and a.mask==0,[a.shattered,a.mask,g.facades.pressure_s])
		if capture and side==1:await snap("slow_shards")
		var overlaps=0
		for i in 222:
			await physics_frame
			if not g._clear(g.tank,g.hull_col,g.tank.transform):overlaps+=1
		keys.clear()
		check("crush_"+str(side),a.mask&bit and bay.depth>.74 and bay.depth<1.11 and g.facades.deepest<=1.11 and absf(g.measured)<.01,[a.mask,bay.depth,g.measured])
		check("solid_and_partial",not overlaps and a.debris.piles.has(bay.slot) and a.debris.piles.size()<=3,[overlaps,a.debris.piles.size()])
		var old=a.mask
		var pos=g.tank.position
		keys[KEY_S]=true
		await ticks(139)
		keys.clear()
		check("exit",pos.distance_to(g.tank.position)>2. and a.mask==old,[pos.distance_to(g.tank.position),a.mask])
		if capture and side==1:await snap("slow_pullback")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(280)
	print("DONE failures=",failures)
	quit(failures)
