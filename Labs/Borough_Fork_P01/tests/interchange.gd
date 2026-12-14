extends "res://tests/run.gd"
const Contact=preload("res://scripts/vehicle_contact.gd")
const HALF=Vector3(1.825,.675,2.975)

func sweep(config,size,x):
	var state=Contact.new()
	state.configure(size,config)
	var held=false
	for i in 360:
		var pose=Transform3D(Basis.IDENTITY,Vector3(x,0,i*.07-12.))
		state.integrate(pose,HALF,.07,1./60.)
		if not held and state.peak>.32:
			var old=state.specific_work
			var snapshot=state.depth.duplicate()
			for j in 120: state.integrate(pose,HALF,0,1./60.)
			check("parked",snapshot==state.depth and old==state.specific_work)
			held=true
	var work=state.specific_work
	for i in range(359,-1,-1):
		state.integrate(Transform3D(Basis.IDENTITY,Vector3(x,0,i*.07-12)),HALF,.07,1./60.)
	check("reverse reuse",absf(state.specific_work-work)<.0001,[work,state.specific_work])
	return work

func run():
	# No vehicle mesh, shader or game scene loaded for this data-only test.
	var cfg=Contact.TABLE.data.saloon.duplicate(true)
	cfg.erase("visual")
	var stock=sweep(cfg,Vector3(1.91,1.54,4.57),0.)
	var flank=sweep(cfg,Vector3(1.91,1.54,4.57),2.04)
	var scratch=sweep(cfg,Vector3(1.91,1.54,4.57),2.71)
	check("width response",stock>flank and flank>scratch and scratch>0,[stock,flank,scratch])
	cfg.rows=5
	cfg.axle_z=1.68
	var longer=sweep(cfg,Vector3(2.04,1.82,5.38),0)
	cfg.yield_scale*=1.3
	var hard=sweep(cfg,Vector3(2.04,1.82,5.38),0)
	check("new config",longer>stock and absf(hard/longer-1.3)<.0001,[stock,longer,hard])
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	var csv=FileAccess.open("res://_qa/velocity.csv",FileAccess.WRITE)
	csv.store_line("course,tick,z,forward_mps,work,force,heave,tilt,total_work,push,pitch_deg,front_y,rear_y,lift_work")
	for code in [17,7,18,8]:
		set_meta("lab_course",code)
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		await ticks(5)
		place(g.tank.position,0,10.)
		key(KEY_W)
		var min_v=10.
		var accel=0.
		var work=0.
		var mass=0.
		var dips=0
		var minima=0
		var previous=10.
		var descending=false
		for i in (450 if code in [8,18] else 208):
			var z=g.tank.position.z
			await physics_frame
			var v=(z-g.tank.position.z)*60.
			if g.wrecks.size():
				work=g.wrecks[0].profile.specific_work
				mass=g.wrecks[0].profile.pushed
			csv.store_csv_line(PackedStringArray([code,i,g.tank.position.z,v,g.burden.work,g.burden.force,g.tank_mesh.position.y,g.tank_mesh.rotation.z,work,mass,rad_to_deg(g.inertia.spring.x),g.inertia.spring.y+2.6*sin(g.inertia.spring.x),g.inertia.spring.y-2.6*sin(g.inertia.spring.x),g.burden.climb]))
			min_v=minf(min_v,v)
			accel=maxf(accel,absf(previous-v))
			if v<previous-.001:
				dips+=1
				descending=true
			if v>previous+.001 and descending:
				minima+=1
				descending=false
			previous=v
		key(KEY_W,false)
		if code in [8,18]:
			check("solid "+str(code),g.crush_count==0 and g.measured<.001 and g.blocked_impacts==1 and g.coaches[0].slides>.05 and not g._overlap(g.coaches[0].p,g.coaches[0].p.origin-g.tank.position,g.tank.rotation.y,-.01) and g.stance.top==0.,[g.measured,g.tank.position,g.blocked_impacts])
			continue
		check("contact "+str(code),g.crush_count==1 and min_v>6.0 and min_v<9.999 and accel<.10 and mass>0 and work>0,[min_v,accel,dips,minima,work,mass])
	csv.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
