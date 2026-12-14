extends "res://tests/run.gd"
var last_run={}
var result={}
var rows
var trial=1.0
var route=""
func sample_step(idx):
	rows.store_csv_line(PackedStringArray([trial,route,idx,g.tank.position.z,g.measured*3.6,rad_to_deg(g.tank.rotation.y),rad_to_deg(g.tank_mesh.rotation.x),g.tank_mesh.position.y,g.burden.force]))

func stopping(brake):
	route="brake" if brake else "release"
	place(Vector3(0,0,38),0,10.)
	if brake: key(KEY_SPACE)
	var start_z=g.tank.position.z
	var count=0
	for i in 780:
		await physics_frame
		sample_step(i+1)
		count=i+1
		if g.measured<.00001: break
	if brake: key(KEY_SPACE,false)
	result[route]=start_z-g.tank.position.z
	check(route,g.measured<.00001 and g.stop_normal.is_zero_approx(),[count/60.,start_z-g.tank.position.z])

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",0)
	rows=FileAccess.open("res://_qa/v10.csv",FileAccess.WRITE)
	rows.store_line("load_ratio,phase,tick,z,measured_kmh,yaw_deg,pitch_deg,rise_m,contact_decel")
	var packed=load("res://main.tscn")
	for ratio in [.8,1.0,1.5,.4]:
		trial=ratio
		result={}
		g=packed.instantiate()
		g.mass_kg=50000.*ratio
		root.add_child(g)
		current_scene=g
		g.crowd.toggle()
		g.mouse_active=false
		await ticks(5)
		var p
		for item in g.props:
			if item.kind=="car":
				p=item
				break
		print("TRIAL ",trial," body ",g.tank.get_class()," mass field ",("mass" in g.tank)," car ",p.rule," dt ",Engine.physics_ticks_per_second)
		if ratio>.5:
			check("mass",g.inertia.mass_kg==50000.*ratio and g.load_ratio==ratio,g.inertia.mass_kg)
			place(Vector3(0,0,38),0,0)
			route="start"
			key(KEY_W)
			var top=0
			var peak=0.
			for i in 1000:
				await physics_frame
				sample_step(i+1)
				peak=maxf(peak,absf(rad_to_deg(g.tank_mesh.rotation.x)))
				if g.measured>9.999:
					top=i+1
					break
			key(KEY_W,false)
			result.start=top
			result.pitch=peak
			check("accelerate",top>0 and g.crush_count==0 and g.stop_normal.is_zero_approx(),[top/60.,38.-g.tank.position.z,peak])
			await stopping(false)
			await stopping(true)
			route="pivot"
			place(Vector3(0,0,37),0,0)
			key(KEY_A)
			var spin=0
			for i in 96:
				await physics_frame
				sample_step(i+1)
				if spin==0 and g.inertia.yaw_rate>.47999: spin=i+1
			key(KEY_A,false)
			var at_release=g.tank.rotation.y
			var decay=0
			for i in 60:
				await physics_frame
				sample_step(i+97)
				decay=i+1
				if g.inertia.yaw_rate==0.: break
			result.turn=spin
			result.decay=decay
			check("turn",spin>0 and g.inertia.yaw_rate==0.,[spin/60.,rad_to_deg(at_release),decay/60.,rad_to_deg(g.tank.rotation.y-at_release)])
			route="car"
			p.origin=Vector3(0,0,15)
			p.yaw=0.0
			p.node.transform=Transform3D(Basis.IDENTITY,p.origin)
			p.node.reset_physics_interpolation()
			place(Vector3(0,0,31),0,10.)
			var slow=10.
			var rise=0.
			key(KEY_W)
			for i in 208:
				await physics_frame
				sample_step(i+1)
				slow=minf(slow,g.measured)
				rise=maxf(rise,g.tank_mesh.position.y)
			key(KEY_W,false)
			result.contact=slow
			check("car",g.crush_count==1 and g.tank.position.z<6. and slow>0.,[slow*3.6,rise,g.burden.total])
			route="solid"
			for bus in g.props:
				if bus.kind!="bus": continue
				place(bus.origin+bus.node.basis.z*(bus.length+5.25),bus.yaw,8.)
				key(KEY_W)
				var kick=0.
				var last_actual=INF
				var max_rebound=0.
				var lowest_early=INF
				var elapsed=0
				for i in 400:
					await physics_frame
					sample_step(i+1)
					if g.inertia.impact_count>0:
						kick=maxf(kick,absf(g.inertia.spring.x))
						elapsed+=1
						if elapsed<=6: lowest_early=minf(lowest_early,g.measured)
						max_rebound=maxf(max_rebound,g.measured-last_actual)
						last_actual=g.measured
				key(KEY_W,false)
				check("continuous bus contact",lowest_early>3. and max_rebound<.3,[lowest_early,max_rebound])
				result.impulse=absf(g.inertia.impact_impulse)
				result.slide=g.coaches[0].slides
				result.kick=kick
				check("settled after impact",kick>.003 and kick<.15 and g.inertia.impact_count==1 and g.measured<.0001 and absf(g.inertia.spring.x)<.001,[result.impulse,rad_to_deg(kick),g.inertia.impact_count])
			check("hit recorded",result.has("kick"))
			if not last_run.is_empty():
				for k in ["start","brake","release","turn","decay","contact","impulse","slide"]:
					check("mass response "+k,result[k]>last_run[k],[last_run[k],result[k]])
				check("pitch response",absf(result.pitch-last_run.pitch)>.005)
			last_run=result
		else:
			check("lower threshold",p.rule.block)
		g.queue_free()
		await process_frame
		await process_frame
	rows.close()
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
