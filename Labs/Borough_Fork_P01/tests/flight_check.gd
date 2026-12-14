extends "res://tests/run.gd"

func boot(wave:bool):
	set_meta("breakthrough",wave)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	g.blast.dice.seed=6058
	await ticks(6)
	g.mouse_active=false
	g.turret.rotation.y=0.
	g.pan_target=0.
	g.inertia.pan(0.,0.,1./60.)

func actor(i,p):
	g.crowd.alive[i]=true
	g.crowd.pos[i]=p

func fire_click():
	var click=InputEventMouseButton.new()
	click.device=61
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	g._unhandled_input(click)
	g.mouse_active=false

func run():
	set_meta("recorded_keys",{})
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var movie="movie" in OS.get_cmdline_user_args()
	if not movie:
		await boot(false)
		g.set_physics_process(false)
		g.crowd.alive.fill(false)
		place(Vector3(0,0,22))
		for i in 5: actor(i,Vector3(0,0,22.-[2.,4.8,5.3,7.99,24.][i]))
		for dist in [.05,1.,3.,5.5,7.95,12.,34.]:
			g._turn_to(g.tank.position+Vector3.FORWARD*dist,1./60.)
			var prediction=g._predict()
			check("pointer "+str(dist),prediction.id==4 and absf(prediction.point.z+2.)<.001,prediction.point)
		actor(3,Vector3(0,0,14))
		check("first legal",g._predict().id==3)
		actor(3,Vector3(0,0,14.01))
		var initial_y=g.guide.visual_tip.global_position.y
		g._fire()
		g.turret.rotation.y=1.7
		g.tank.position.x=1.
		var error=0.
		for j in 14:
			g._advance_shots(1./60.)
			if g.shots:
				var p=g.shots[0].p
				error=maxf(error,absf(p.x)+absf(p.y-initial_y))
		check("straight under pan",error<.001 and g.detonations==1 and absf(g.last_impact.point.z+2.)<.001,[error,g.last_impact])
		check("no near hit",g.crowd.alive[0] and g.crowd.alive[1] and g.crowd.alive[2] and g.crowd.alive[3])
		g.crowd.alive.fill(false)
		place(Vector3(0,0,22))
		g.turret.rotation.y=0.
		g._fire()
		for i in 84: g._advance_shots(1./60.)
		check("miss exits map",g.shots.is_empty() and g.detonations==1,g.last_impact)
		place(Vector3(6,0,-21),-PI/2)
		g._fire()
		check("near wall blocks",g._predict().blocked and g.shots.is_empty() and g.detonations==1)
		place(Vector3(0,0,-21),-PI/2)
		actor(6,Vector3(11.6,0,-21))
		g._fire()
		for i in 10: g._advance_shots(1./60.)
		check("facade shields",g.crowd.alive[6] and g.detonations==2 and g.wall_count==1,g.last_impact)
		g.crowd.alive.fill(false)
		for i in 5: actor(i,Vector3(0,0,[0.,.5,5.99,6.,8.01][i]))
		var f=g.flights
		var n=f.area(g,Vector3(0,2.19,0),Vector3.FORWARD)
		check("6 inclusive; 8.01 clear",n==4 and g.crowd.alive[4] and not g.crowd.alive[3],n)
		check("falloff",f.flying[-1].v<f.flying[-3].v and f.flying[-1].d.z>.9)
		check("single consumption",f.area(g,Vector3(0,2.19,0),Vector3.FORWARD)==0)
		await boot(false)
		place(Vector3(0,0,24))
		g.crowd.alive.fill(false)
		actor(0,Vector3(0,0,18.5))
		actor(1,Vector3(0,0,13.1))
		await ticks(2)
		await snap("blind")
		fire_click()
		await ticks(2)
		check("close bystander ignored",g.detonations==0 and g.shots.size()==1)
		await ticks(7)
		check("near area only",g.detonations==1 and g.last_impact.direct==1 and g.last_impact.count==2,g.last_impact)
		await tap(KEY_F)
		check("on foot",g.on_foot and not g.guide.visible)
	await boot(true)
	if movie:
		await ticks(27)
	else:
		await ticks(20)
		await snap("ready")
	check("no idle hit",g.flights.launched==0 and g.wave.remaining==660)
	check("crowd ahead",g.prediction.id>=0 and g.prediction.point.distance_to(g.tank.position)>8.,[g.prediction.point,g.prediction.id])
	var start=g.tank.position
	var predicted=g.prediction.point
	var secondary=g.crowd.dividers.falls
	var init=g.wave.remaining+g.crowd.alive.count(true)

	fire_click()
	await ticks(1)
	check("in flight",g.detonations==0 and g.shots.size()==1)
	fire_click()
	await ticks(6)
	var hits=g.flights.launched
	check("one burst",g.detonations==1 and g.last_impact.count==hits and hits>10 and hits<400,[g.last_impact,hits,predicted])
	var total=hits+g.crowd.dividers.falls-secondary
	var lost=init-g.wave.remaining-g.crowd.alive.count(true)
	check("all rendered",g.flights.pool.visible_instance_count==total and lost==total,[g.flights.pool.visible_instance_count,lost,hits,total])
	check("bounded shot drift",g.shot_pose.fires==1 and start.distance_to(g.tank.position)>.005 and start.distance_to(g.tank.position)<.16 and g.speed==0.,g.tank.position-start)
	if not movie:
		await snap("burst")

	await ticks(14)
	if not movie:
		await snap("flight")

	await ticks(158)
	check("landed",g.flights.landed==hits and g.flights.flying.is_empty() and g.flights.pool.visible_instance_count==0,[g.flights.landed,g.flights.peak])
	if not movie:
		await snap("result")
		await tap(KEY_Z)
		check("hidden crowd",g._predict().id<0)
		await boot(true)
		await ticks(35)
		begin("blast_rush")
		fire_click()
		await ticks(180)
		finish()
		check("plumes recycled",g.plumes.all(func(p):return not p.cloud.visible))
		check("profile",g.flights.launched>10 and g.flights.launched<400 and g.detonations==1,g.flights.launched)
	else:
		await ticks(10)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
