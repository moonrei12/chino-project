extends "res://tests/long_road.gd"

func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	await ticks(6)
	g.mouse_active=false
	check("default",g.road600 and g.supply.enabled and g.wave.count_in_view(g.camera)==600,g.view_panel.values)
	g.supply.rng.seed=6142
	var w=g.wave
	var initial=g.view_panel.values.duplicate()
	for yaw in [38.5,0.,90.,180.,-90.]:
		var prefs=initial.duplicate()
		prefs[3]=yaw
		g.view_panel.apply(prefs)
		var low=600
		var high=0
		for t in 163:
			if t%80==0:
				var remove=575 if w.remaining==600 else 54
				for i in w.capacity:
					if w.down[i]!=0.:continue
					w.down[i]=3.
					w.remaining-=1
					w.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
					remove-=1
					if remove<=0:break
			await physics_frame
			var n=w.count_in_view(g.camera)
			low=mini(low,n)
			high=maxi(high,n)
		check("recovery",low>=50 and high<=60 and w.remaining==w.down.count(0.),[yaw,low,high,w.remaining,g.supply.supplied])
	await tap(KEY_T)
	check("toggle",not g.supply.enabled)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
