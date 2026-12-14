extends "res://tests/flight_check.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("road600",true)
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(true)
	await ticks(65)
	check("600 in view",g.wave.count_in_view(g.camera)==600,g.wave.count_in_view(g.camera))
	var total=0
	var organs=0
	var peak=0
	begin("street600fx_rush")
	for frame in 390:
		if frame in [6,62,126,204,264,332]:fire_click()
		if frame==55:key(KEY_W)
		if frame==332:key(KEY_W,false)
		await physics_frame
		if total!=g.scene_fx.sequence:
			total=g.scene_fx.sequence
			organs=maxi(organs,g.bits.last_gust.get("Leaf",0)+g.bits.last_gust.get("Twig",0))
		peak=maxi(peak,g.flights.flying.size())
	finish()
	check("600 fx",g.detonations>0 and peak>0 and organs>0,[total,g.detonations,peak,organs,g.wave.remaining])
	await ticks(220)
	check("pool cleared",g.scene_fx.pool.all(func(f):return not f.node.visible and not f.ring.visible))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
