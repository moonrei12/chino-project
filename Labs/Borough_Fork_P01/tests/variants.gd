extends "res://tests/long_road.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("road600",false)
	await boot(false)
	g.crowd.toggle()
	var a=g.articulation
	var road=g.roadbed
	g.view_panel.apply([15.,43.,54.,10.,0.,8.])
	road.pattern_rng.seed=7714
	g.scene_fx.effect_rng.seed=1803
	place(Vector3(-3.1,0.,87.))
	await ticks(15)
	wheel(MOUSE_BUTTON_WHEEL_UP,2)
	await ticks(86)
	var saved=a.target
	key(KEY_Q)
	await ticks(145)
	check("held",a.low_hold and a.angle==a.LOWER_STOP and saved==3.,[a.angle,saved])
	wheel(MOUSE_BUTTON_WHEEL_UP)
	check("wheel guarded",a.target==saved)
	await snap("low_hold")
	var wide=Camera3D.new()
	g.add_child(wide)
	wide.fov=47.
	g.hud.get_parent().visible=false
	var profiles=[]
	var fx=[]
	var points=[]
	for k in 2:
		if k==1:
			place(Vector3(3.1,0.,87.))
			await ticks(145)
		var at:Vector3=g.prediction.point
		wide.position=at+Vector3(4.2,15.,21.)
		wide.look_at(at+Vector3(0,3.9,1.3))
		wide.make_current()
		wide.reset_physics_interpolation()
		await ticks(20)
		print("CUT ",Engine.get_process_frames())
		var prev=g.detonations
		fire_click()
		await ticks(18)
		check("live input "+str(k),g.detonations==prev+1 and g.last_impact.get("road_changed",false),g.last_impact.get("point"))
		if g.detonations<=prev:break
		var point=g.last_impact.point
		points.append(point)
		profiles.append(road.last_profile)
		fx.append(g.scene_fx.billow)
		var tag="rolling" if g.scene_fx.billow else "classic"
		await snap(tag+"_early")
		await ticks(24)
		await snap(tag+"_bloom")
		await ticks(43)
		await snap(tag+"_high")
		await ticks(163)
		check("pool clear",g.scene_fx.pool.all(func(f):return not f.node.visible and not f.ring.visible))
		if k==0:
			key(KEY_Q,false)
			await ticks(148)
			check("restored",not a.low_hold and a.angle==saved,[a.angle,a.target])
			key(KEY_Q)
	key(KEY_Q,false)
	check("profiles",profiles.size()==2 and profiles[0]!=profiles[1],profiles)
	check("effects",fx.size()==2 and fx[0]!=fx[1],fx)
	if points.size()==2:
		var cam=Camera3D.new()
		g.add_child(cam)
		var mid:Vector3=(points[0]+points[1])*.5
		cam.position=mid+Vector3(0,9.,4.3)
		cam.fov=40.
		cam.look_at(mid)
		cam.make_current()
		g.hud.get_parent().visible=false
		await ticks(12)
		await snap("both_profiles")
		for p in points:
			var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*2.,4096))
			check("visual physics match",not hit.is_empty() and hit.position.y<-.23 and absf(road.height_at(p)-hit.position.y)<.002,road.height_at(p))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(230)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
