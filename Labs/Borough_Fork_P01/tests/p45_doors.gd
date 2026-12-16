extends "res://tests/p42_fleet.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(35)
	var types={}
	for c in g.coaches:
		var kind=c.p.node.get_meta("crush_type")
		if c.p.profile.fleet and not types.has(kind):types[kind]=c
		if c.p.origin.distance_to(g.point(0.,7.))<15.:place_car(c,84.+c.p.actor_id*12.,55.,0.)
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.fov=33.
	cam.current=true
	for name in ["suv","van","truck","bus"]:
		var c=types[name]
		var p=c.p
		var f=p.profile
		var m=f.panel_motion
		place_car(c,0.,7.,90.)
		m.rolls=Vector2(.015,.015)
		m.seed_value=.13
		var center=p.origin+Vector3.UP*f.half.y
		var side=1.
		if name=="bus":side=-1.
		var view=p.node.basis*Vector3(-side*1.55,.86,side*1.39)
		cam.global_position=center+view*p.length*1.46
		cam.look_at(center)
		cam.reset_physics_interpolation()
		await ticks(20)
		await snap("p45_"+name+"_closed")
		m.impact(side,0.,6.7)
		await ticks(64)
		check(name+" open",m.angles.x>.55 and m.angles.y>.6,m.angles)
		check(name+" bonnet",m.hood_angle>.5 and m.bay.visible if name in ["van","suv"] else m.hood_angle==0.,m.hood_angle)
		await snap("p45_"+name+"_open")
		if not f.heavy:
			cam.global_position=center+p.node.basis*Vector3(-2.,1.1,-2.21)*p.length
			cam.look_at(center)
			cam.reset_physics_interpolation()
			await ticks(16)
			await snap("p45_"+name+"_nose")
			for i in f.depth.size():f.depth[i]=.81
			f.peak=.81
			f._refresh()
			for j in 50:m.step(f,Transform3D.IDENTITY,Vector3.ZERO,0.,1./60.)
			check(name+" fold",m.angles.x<.12 and m.angles.y<.09 and m.hood_angle<.05,m.angles)
		place_car(c,84.+c.p.actor_id*12.,55.,0.)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
