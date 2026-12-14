extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	set_meta("packed_trial",true)
	var args=OS.get_cmdline_user_args()
	var lite="lite" in args
	set_meta("swarm_lite",lite)
	var stress="fx" in args
	var light="light" in args
	var free="free" in args
	var tag=("sp_lite_" if lite else "sp_swarm_")+("fx" if stress else ("light" if light else ("free" if free else "load")))
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(true)
	g.wave.resistance=not free
	g.wave.mass_scale=.35 if light else 1.
	await ticks(27)
	var initial=g.wave.count_in_view(g.camera)
	var quadrants=[0,0,0,0]
	for p in g.wave.pos:
		var delta=p-g.tank.position
		if delta.length_squared()<64.:
			quadrants[int(delta.x>0.)+2*int(delta.z>0.)]+=1
	check("surround",g.wave.remaining==(840 if lite else 1200) and quadrants.min()>=12 and initial>=140,[initial,g.wave.capacity,quadrants])
	if not headless:await snap(tag+"_start")
	# Do not charge the synchronous PNG readback/encoder to the first sample.
	await ticks(16)
	var start=g.tank.position
	var peak=0.
	var count=0
	var moving=0
	var stalled=0
	var max_fx=0
	var minimum=999.
	var max_frag=0
	begin(tag+"_rush")
	key(KEY_W)
	for i in 300:
		if stress:
			g.coax.held=i<240
			if i in [8,90,174,253]:fire_click()
		await physics_frame
		if i>65:
			minimum=minf(minimum,g.measured)
			if g.measured<.06:stalled+=1
		if i%10==0:
			max_fx=maxi(max_fx,g.scene_fx.pool.filter(func(o):return o.node.visible).size())
			max_frag=maxi(max_frag,g.fragments.size())
			moving=maxi(moving,g.flights.flying.size())
		peak=maxf(peak,g.wave.load_ratio)
		count=maxi(count,g.wave.front_count)
	finish()
	key(KEY_W,false)
	g.coax.held=false
	var distance=start.distance_to(g.tank.position)
	print("TRAVEL ",tag," ",distance," peak ",peak," queue ",count," min speed ",minimum," stalled ",stalled," flying ",moving," fx ",max_fx," fragments ",max_frag)
	check("progress",distance>2.0 and stalled==0)
	if free:check("no drag",peak==0.)
	elif not stress:check("resistance",peak>.09)
	if stress:check("concurrent",max_fx>=2 and g.coax.shots>8)
	if not headless:await snap(tag+"_end")
	g.crowd.toggle()
	await ticks(90)
	check("released",g.wave.load_ratio<.01)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
