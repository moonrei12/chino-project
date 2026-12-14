extends "res://tests/run.gd"

func boot():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(4)
	g.set_physics_process(false)
	g.set_process(false)
	g.mouse_active=false
	g.turret.rotation.y=0.
	g.pan_target=0.
	g.blast.dice.seed=111

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",true)
	await boot()
	var preset=g.common
	check("mask sharing",g.tank.collision_mask==11 and g.foot.collision_mask==3 and g.flights.common==preset)
	check("shape",g.hull_col.shape.size==preset.hull_size and g.crowd.moving_box.is_equal_approx(Vector2(1.85,3.)) and g.crowd.rest_box.is_equal_approx(Vector2(2.1,3.24)))
	for i in 4:
		var pt=g.tank.position+[Vector3(1.849,0,0),Vector3(1.851,0,0),Vector3(0,0,2.999),Vector3(0,0,3.001)][i]
		g.crowd.pos[i]=pt
		g.wave.pos[i]=pt
	g.crowd.step(1./60.,g.tank.position,g.tank,true)
	g.wave.step(1./60.,g.tank.position,g.tank,true)
	for i in 4:
		check("same hull "+str(i),g.crowd.alive[i]==(i%2==1) and (g.wave.down[i]==0.)==g.crowd.alive[i])
	preset.brightness=.2
	preset.mass_kg=41000.
	set_meta("breakthrough",false)
	set_meta("lab_course",17)
	var initial_point=Vector3.ZERO
	for day in ["day","night"]:
		var prev=-1.
		for v in [0.,.5,1.]:
			await boot()
			var c=g.common
			check("independent "+day,c!=preset and c.brightness==1. and c.mass_kg==50000.,[c.brightness,c.mass_kg])
			g.crowd.toggle()
			g._set_night(day=="night")
			var sun=g.sun.light_energy
			var exposure=g.env.tonemap_exposure
			c.brightness=v
			place(Vector3(0.,0.,28.))
			g._update_camera(1.)
			g.camera.reset_physics_interpolation()
			g.pending_fire=true
			var dt=1./60.
			g._physics_process(dt)
			check("flash",absf(g.flash.light_energy-v*3.5*5./6.)<.001 and g.flash.omni_range==12. and g.guide.fx_gain==v,[day,v,g.flash.light_energy])
			for i in 8:
				if g.detonations>0: break
				g._physics_process(dt)
			check("same damage",g.detonations==1 and g.last_impact.vehicles==1 and g.sun.light_energy==sun and g.env.tonemap_exposure==exposure)
			if initial_point==Vector3.ZERO: initial_point=g.last_impact.point
			var shader_gain=g.plumes[1].cloud.material_override.get_shader_parameter("gain")
			check("impact",absf(g.blast_light.light_energy-v*14.)<.001 and absf(shader_gain-v)<.001 and g.last_impact.point.is_equal_approx(initial_point),[day,v,g.blast_light.light_energy,shader_gain,g.last_impact.point])
			if not headless:
				g._physics_process(dt)
				for i in 5: await RenderingServer.frame_post_draw
				var screen=root.get_texture().get_image()
				var id=day+"_"+str(int(v*100))
				check(id,screen.save_png(out+id+".png")==OK)
				var center=Vector2i(g.camera.unproject_position(initial_point))
				var lum=0.
				for y in range(center.y-48,center.y+48):
					for x in range(center.x-48,center.x+48):
						lum+=screen.get_pixel(x,y).get_luminance()
				lum/=9216.
				print("LUMA ",id," ",lum," ",center)
				check("brighter",lum>prev+.002)
				prev=lum
			for i in 22: g._physics_process(dt)
			check("fade",g.flash.light_energy==0. and g.blast_light.light_energy==0.)
	g.common.night_gain=.25
	check("night gain",g.common.gain(false)==1. and is_equal_approx(g.common.gain(true),.25))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)