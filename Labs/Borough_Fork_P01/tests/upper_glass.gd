extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var id=a.facade_ids[1]
	var f=g.facades.faces[id]
	var bay=f.bays[6]
	var bit=1<<bay.slot
	var p=bay.at
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),p-f.n*6.6)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(54)
	check("intact",a.upper_broken==0 and a.upper_cracks==0)
	g.facades.open(id,3,.87)
	check("pressure_only",a.upper_broken==0 and a.upper_cracks==0)
	var saved=g.camera.global_transform
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var target=p+Vector3.UP*3.67
	g.camera.global_position=target-f.n*12.1+f.t*1.6+Vector3.UP*2.4
	g.camera.look_at(target)
	await ticks(8)
	await snap(tag+"_before")
	var at=p+Vector3.UP*1.85
	var ray=g.get_world_3d().direct_space_state
	var hit=ray.intersect_ray(PhysicsRayQueryParameters3D.create(at-f.n,at+f.n,g.WALL))
	if not hit or hit.collider!=bay.body:
		print("BAD HIT ",hit)
		quit(1)
		return
	var n=g.facades.burst({"point":hit.position,"wall":hit,"dir":f.n})
	check("direct",n>0 and a.upper_broken==bit and a.mask&bit,[n,a.upper_broken,a.upper_cracks,a.mask])
	check("bounded",a.glass_rain.size()==2 and a.glass_rain[0].amount==16)
	check("one_direct",g.facades.fall.serial==1)
	await ticks(10)
	await snap(tag+"_rain")
	await ticks(38)
	await snap(tag+"_fall")
	await ticks(44)
	await snap(tag+"_ground")
	await ticks(118)
	check("released",not g.facades.fall.is_processing())
	await snap(tag+"_after")
	check("expired",not a.glass_rain[0].emitting)
	a.shock_window(f,6,true)
	check("no_replay",not a.glass_rain[0].emitting and not a.glass_rain[1].emitting)
	var probe=at+Vector3.UP*4.
	var upper=ray.intersect_ray(PhysicsRayQueryParameters3D.create(probe-f.n,probe+f.n,g.HARD))
	check("structure",upper and upper.collider.get_meta("catalog","")=="UpperStorey")
	check("shared_mask",a.materials.Glass.get_shader_parameter("upper_broken")==bit)
	for k in [5,7]:a.shock_window(f,k,false)
	check("other_panes",a.upper_broken==bit and a.upper_cracks!=0)
	g.camera.global_transform=saved
	g.tank.show()
	for child in g.get_children():
		if child is CanvasLayer:child.show()
	await ticks(9)
	await snap(tag+"_play")
	g.facades.fall.start(f,bay,at)
	await ticks(34)
	await snap(tag+"_gamefall")
	await ticks(175)
	if "compare" in OS.get_cmdline_user_args():
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		for i in 4:
			var enabled=i%4==1 or i%4==2
			a.materials.Glass.set_shader_parameter("upper_broken",a.upper_broken if enabled else 0)
			a.materials.Glass.set_shader_parameter("upper_cracks",a.upper_cracks if enabled else 0)
			await ticks(9)
			begin(tag+("_on_" if enabled else "_off_")+str(i))
			if enabled:
				g.facades.fall.start(f,bay,at)
				a.glass_rain[0].restart()
			await ticks(201)
			check("batch_cleanup",not g.facades.fall.is_processing())
			finish()
	for i in 6:g.facades.fall.start(f,bay,at)
	check("three_effect_limit",g.facades.fall.slots.size()==3)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(250)
	print("DONE failures=",failures)
	quit(failures)