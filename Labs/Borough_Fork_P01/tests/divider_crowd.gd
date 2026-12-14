extends "res://tests/flight_check.gd"

func clear_cast():
	g.crowd.alive.fill(false)
	g.wave.down.fill(2.)
	g.wave.remaining=0
	for i in g.wave.TOTAL:g.wave.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
	g.flights.flying.clear()

func extra(i,p):
	g.wave.pos[i]=p
	g.wave.down[i]=0.
	g.wave.remaining+=1
	g.wave.speed[i]=Vector3.ZERO

func button(pressed):
	var e=InputEventMouseButton.new()
	e.device=61
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=pressed
	g._input(e)
	g._unhandled_input(e)
	g.mouse_active=false

func lineup():
	clear_cast()
	actor(0,Vector3(0,0,17))
	actor(1,Vector3(0,0,21))
	actor(2,Vector3(1,0,20))
	extra(0,Vector3(0,0,15))
	extra(1,Vector3(0,0,19))
	g.crowd._draw()
	g.wave.step(1./60.,g.tank.position,g.tank,false)

func run():
	set_meta("recorded_keys",{})
	await boot(true)
	g.set_physics_process(false)
	g.view_panel.apply(g.view_panel.DEFAULT)
	clear_cast()
	var f=g.flights
	var c=g.crowd
	var w=g.wave
	var div=c.dividers
	var gun=g.tip_node
	place(Vector3(0,0,25))
	g.turret.rotation.y=0.
	var tip=gun.to_global(g.tip_offset)
	actor(0,tip.slide(Vector3.UP))
	extra(0,tip.slide(Vector3.UP)+Vector3.BACK*.9)
	for j in 24:
		w.phase[0]=j/24.
		c.walk[0]=j*TAU/24.
		f.sweep(g,gun.global_position+Vector3.RIGHT*.04,tip+Vector3.RIGHT*.04,gun.global_position,tip,1./60.)
	check("24 poses flat road no shove",f.contacts==0 and c.alive[0] and w.remaining==1,[tip,f.actor_top(c,0,false,c.pos[0]),f.actor_top(w,0,true,w.pos[0])])
	var low=Vector3.DOWN*.34
	f.sweep(g,gun.global_position+low+Vector3.RIGHT*.04,tip+low+Vector3.RIGHT*.04,gun.global_position+low,tip+low,1./60.)
	check("lowered test pose contacts",f.contacts>0 and not c.alive[0],f.contacts)
	clear_cast()
	place(Vector3(8.1,0.,16.))
	g.turret.rotation.y=-PI*.5
	g._update_camera(1.)
	var seen=0
	for j in 32:
		g.turret.rotation.y=j*TAU/32.
		g.cover.step(g,.25)
		seen+=g.cover.active
	g.turret.rotation.y=-PI*.5
	g.cover.step(g,.25)
	g.prediction=g._predict()
	check("tip behind facade, deck visible",seen==0 and g.prediction.blocked,[seen,gun.to_global(g.tip_offset)])
	g.guide.update_view(g.camera,gun.to_global(g.tip_offset),g.prediction,.2,true)
	c._draw()
	await ticks(4)
	await snap("deck_tip")
	place(Vector3(9.98,0.,16.))
	g._update_camera(1.)
	g.cover.step(g,.25)
	check("central deck hidden",g.cover.active>0,g.cover.active)
	g.guide.update_view(g.camera,gun.to_global(g.tip_offset),g._predict(),.2,true)
	await ticks(4)
	await snap("deck_center")
	place(Vector3(0,0,25))
	g._update_camera(1.)
	g.cover.step(g,.25)
	g.turret.rotation.y=0.
	var mg=g.coax
	lineup()
	c._draw()
	w.step(1./60.,g.tank.position,g.tank,false)
	await ticks(4)
	g.guide.update_view(g.camera,gun.to_global(g.tip_offset),g._predict(),.2,true)
	button(true)
	mg.step(g,.2,true)
	button(false)
	for j in 7:
		f.step(1./60.,true)
	c._draw()
	await ticks(2)
	await snap("mg_cast")
	g.guide.clear_fx()
	mg.dice.seed=114
	var counts=[]
	for j in 12:
		lineup()
		button(true)
		button(false)
		mg.step(g,.2,true)
		counts.append(mg.last_count)
		if mg.last_count!=mg.capacity or c.alive[1] or w.down[1]==0. or not c.alive[2] or w.down[0]!=0. or c.alive[0]!=(mg.capacity==2):failures+=1
	check("one hit and sorted 2/3 across batches",2 in counts and 3 in counts and c.harm.hp[1]==0 and w.harm.hp[1]==0 and g.detonations==0,counts)
	lineup()
	button(true)
	var prev=mg.shots
	for j in 32:mg.step(g,1./60.,true)
	button(false)
	var stopped=mg.shots
	for j in 18:mg.step(g,1./60.,true)
	check("hold release",stopped-prev>=4 and mg.shots==stopped and w.remaining==0 and c.alive[2],[stopped-prev,mg.shots])
	clear_cast()
	place(Vector3(0,0,-21),-PI*.5)
	actor(0,Vector3(14,0,-21))
	extra(1,Vector3(6,0,-21))
	button(true)
	mg.step(g,.2,true)
	mg.step(g,.2,false)
	check("building blocks and cancel",c.alive[0] and w.remaining==0 and not mg.held and mg.last_count==1,[mg.last_count,mg.held])
	clear_cast()
	var b=g.concrete.blocks[2]
	var rb=b.body
	var old=rb.transform
	rb.rotation.y=.73
	var n=rb.basis.z
	var pt=(rb.position+n*.43).slide(Vector3.UP)
	div.prepare(g.concrete.blocks)
	var projected=div.resolve(pt)
	check("street rotated persistent contact",projected.distance_to(pt)>.19 and div.resolve(projected).is_equal_approx(projected),[pt,projected])
	rb.linear_velocity=n*.64
	actor(3,pt)
	var pushed=div.resolve(pt,c,3,f)
	check("slow push stays alive",c.alive[3] and pushed.distance_to(pt)>.19)
	rb.linear_velocity=Vector3.ZERO
	rb.angular_velocity=Vector3.UP*3.
	var edge=pt-rb.basis.x*1.12
	actor(4,edge)
	div.resolve(edge,c,4,f)
	check("rotating corner",not c.alive[4])
	rb.rotation.x=PI*.5
	div.prepare(g.concrete.blocks)
	check("overturned footprint",div.resolve(pt).distance_to(pt)>.22)
	b.broken=true
	div.prepare(g.concrete.blocks)
	check("broken releases",div.resolve(pt)==pt)
	b.broken=false
	rb.transform=old
	var measured=[]
	for populated in [true,false]:
		set_meta("lab_course",4)
		await boot(true)
		clear_cast()
		place(Vector3(0,0,30),0.,4.)
		g._update_camera(1.)
		var divider=g.concrete.blocks[0]
		if populated:
			actor(0,Vector3(-.62,0,22.5))
			extra(1,Vector3(.62,0,22.5))
		key(KEY_W)
		var gap=0.
		var max_error=0.
		var hit=false
		for j in 73:
			await physics_frame
			if populated and g.crowd.dividers.falls>=2:
				if not hit:
					hit=true
					gap=g.tank.position.z-maxf(g.crowd.pos[0].z,g.wave.pos[1].z)
					print("PUSH tick=",j," divider=",divider.body.position," speed=",divider.body.linear_velocity," hull=",g.tank.position," gap=",gap)
				for body in g.flights.flying:
					max_error=maxf(max_error,g.crowd.dividers.resolve(body.p).distance_to(body.p))
			if populated and j==52:snap("divider_impact")
		key(KEY_W,false)
		measured.append(30.-g.tank.position.z)
		if populated:
			check("both populations fall before hull",hit and gap>3.1 and g.crowd.dividers.falls==2 and g.flights.tossed+g.flights.pressed==0,[gap,g.crowd.dividers.falls,g.crowd.dividers.pushes,g.flights.contacts])
			check("settling actors stay outside",max_error<.01,max_error)
	check("same travel with and without zombies",absf(measured[0]-measured[1])<.025,measured)
	await ticks(1)
	var trial=InputEventKey.new()
	trial.device=61
	trial.physical_keycode=KEY_H
	trial.pressed=true
	trial.shift_pressed=true
	g._unhandled_input(trial)
	await scene_changed
	g=current_scene
	await ticks(6)
	g.mouse_active=false
	key(KEY_W)
	await ticks(183)
	key(KEY_W,false)
	check("shift H live course",g.crowd.dividers.falls>0,[g.crowd.dividers.falls,g.crowd.dividers.pushes,g.tank.position,g.concrete.blocks[0].broken])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
