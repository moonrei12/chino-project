extends "res://tests/flight_check.gd"

# Same camera, same initial crowd and road edits. Only the extra gravel differs.
func run():
	set_meta("recorded_keys",{})
	set_meta("road600",true)
	var enabled="stones" in OS.get_cmdline_user_args()
	var tag="chips600_"+("on" if enabled else "off")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	seed(1214)
	await boot(true)
	var r=g.scene_fx.residue
	r.stone_rng.seed=2646
	g.roadbed.pattern_rng.seed=911
	var points=[]
	for i in 24:
		var p=Vector3(-6.+4.*(i%4),0.,g.tank.position.z-5.-float(int(i/4))*4.)
		points.append(p)
		if enabled:r.scatter(g.roadbed,p)
	await ticks(65)
	check("600 in view",g.wave.count_in_view(g.camera)==600,g.wave.count_in_view(g.camera))
	var cost=0
	var changes=0
	var slowest=0
	var road_max=0
	begin(tag)
	for i in 360:
		if i%30==0:
			var at=points[(i/30*7)%24]
			if g.roadbed.dent(at):
				changes+=1
				road_max=maxf(road_max,g.roadbed.last_ms)
				if enabled:
					var before=Time.get_ticks_usec()
					r.scatter(g.roadbed,at)
					var spent=Time.get_ticks_usec()-before
					cost+=spent
					slowest=maxi(slowest,spent)
		await physics_frame
	finish()
	check("road edits",changes==12,[changes,r.stored,r.high_water,cost,slowest,road_max])
	check("bounded",r.stored==(768 if enabled else 0) and r.high_water==(128 if enabled else 0))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
