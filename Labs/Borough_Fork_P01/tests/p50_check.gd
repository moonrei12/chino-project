extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(25)
	g.set_physics_process(false)
	var rng=RandomNumberGenerator.new()
	rng.seed=50211
	var errors=0
	var checked=0
	for c in g.coaches:
		var kind=c.p.node.get_meta("crush_type")
		var f=c.p.profile
		for iteration in 10:
			var a=preload("res://_qa/p50_prior/vehicle_contact.gd").new()
			var b=preload("res://scripts/vehicle_contact.gd").new()
			for obj in [a,b]:
				obj.configure(f.half*2.,f.spec)
				obj.track_contact=f.track_contact
			var heading=Basis(Vector3.UP,rng.randf_range(-PI,PI))
			var side=rng.randf_range(-3.,3.)
			for j in 90:
				var pose=Transform3D(heading,Vector3(side,0.,j*.22-10.))
				var stroke=0. if j%8==0 else .22
				var ext=g.hull_col.shape.size*.5
				var x=a.integrate(pose,ext,stroke,1./60.)
				var y=b.integrate(pose,ext,stroke,1./60.)
				checked+=1
				if x!=y or a.probes!=b.probes or a.depth!=b.depth or a.shattered!=b.shattered or a.torn!=b.torn or a.spin!=b.spin or a.just_broke!=b.just_broke or a.changed!=b.changed:
					if errors==0:print("MISMATCH ",kind,j,x,y)
					errors+=1
	check("crush identical",errors==0,[checked,errors])
	var ref=preload("res://_qa/p50_prior/cover_view.gd").new()
	var opt=preload("res://scripts/cover_view.gd").new()
	for section in g.cover.groups:
		for view in [ref,opt]:
			var clone=section.duplicate()
			clone.parts=[]
			view.groups.append(clone)
	var count=0
	errors=0
	for j in 720:
		var group=opt.groups[j%opt.groups.size()]
		g.tank.position=group.root.global_transform*group.box.get_center()+Vector3(rng.randf_range(-12.,12.),0.,rng.randf_range(-12.,12.))
		g.tank.position.y=0.
		g.tank.rotation.y=rng.randf_range(-PI,PI)
		g.camera.position=g.tank.position+Vector3(rng.randf_range(-24.,24.),rng.randf_range(5.,31.),rng.randf_range(-24.,24.))
		for view in [ref,opt]:
			view.enabled=j%11!=0
			view.step(g,.01667)
		count+=opt.active
		for i in ref.groups.size():
			var x=ref.groups[i]
			var y=opt.groups[i]
			if x.mix!=y.mix or x.radius!=y.radius or x.hold!=y.hold:errors+=1
	check("cover identical",errors==0 and count>0,[opt.groups.size()*720,count,errors])
	var delta=0.
	var n=0
	var loaded=0
	g.wrecks.clear()
	for c in g.coaches:g.wrecks.append(c.p)
	for j in 180:
		var a=g.wrecks[j%g.wrecks.size()]
		g.tank.position=a.node.position+Vector3(rng.randf_range(-2.,2.),0.,rng.randf_range(-2.,2.))
		g.tank.rotation.y=rng.randf_range(-PI,PI)
		g.suspension.align(g)
		for b in g.suspension.bodies:
			var p=g.tank.position+g.tank.basis.z*b.base.z+g.tank.basis.x*b.base.x
			var y=g.roadbed.paving_height(p)
			for w in g.wrecks:
				var q=(p-w.node.position).rotated(Vector3.UP,-w.yaw)
				var edge=maxf(absf(q.x)-w.width-.20,absf(q.z)-w.length)
				if edge<=.50:y=maxf(y,w.profile.support(q)*(1.-smoothstep(-.22,.5,edge)))
			delta=maxf(delta,absf(b.support_y-y))
			n+=1
			if y>.1:loaded+=1
	check("wreck heights",delta<.00001 and loaded>100,[n,loaded,delta])
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)