extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	out+="dust_fan/"
	var previous=100.
	for code in [31,32,30,33,34]:
		await boot(code)
		var c=g.coaches[0]
		var p=c.p
		var start=p.origin
		var hit={"vehicle":p,"point":start+Vector3.UP,"dir":Vector3.FORWARD}
		g.blast.apply(g,hit)
		var first=c.blast_speed
		await ticks(98)
		var dist=start.distance_to(p.origin)
		print("SHIFT ",g.VEHICLE_LANE[g.vehicle_lane]," ",[p.mass_kg,first,dist,p.destroyed,c.slides])
		check("mass",dist>0. and first<previous)
		previous=first
		hit.point=p.origin+Vector3.UP
		g.blast.apply(g,hit)
		await ticks(20)
		check("one burst",p.destroyed and p.bursts==1 and c.slides>dist and p.scatter>.01,[p.bursts,c.slides,dist])
	await boot(0)
	place(Vector3(-1.,0,76.),-PI*.5)
	g.turret.rotation.y=0.
	g.mouse_active=false
	g.hud.get_parent().visible=false
	g.view_panel.apply([13.,46.,38.,-71.,0.,6.])
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(18)
	if not headless:await snap("wall_before")
	g.pending_fire=true
	await ticks(35)
	check("bay",g.facades.cut_count>0,[g.facades.cut_count,g.last_impact])
	var first=g.facades.deepest
	if not headless:await snap("wall_dust")
	await ticks(39)
	g.pending_fire=true
	await ticks(42)
	check("repeat",g.facades.deepest>first and g.facades.deepest<=3.,[first,g.facades.deepest])
	await ticks(191)
	var core=g.flights.ray(Vector3(0,1.2,76),Vector3(22,1.2,76))
	check("core",core and core.position.x<=15.01 and core.position.x>=14.96,core.get("position"))
	if not headless:await snap("wall_after")
	var old=g.facades.cut_count
	var event={"point":Vector3(10.7,1.,85.),"dir":Vector3.RIGHT,"wall":{}}
	g.facades.burst(event)
	check("adjacent",g.facades.cut_count>old,[old,g.facades.cut_count])
	var fixed=g.facades.cut_count
	event.point=Vector3(0.,1.,85.)
	g.facades.burst(event)
	check("distant",fixed==g.facades.cut_count)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
