extends "res://tests/flight_check.gd"
var readback:=PackedFloat32Array()

func sample_gpu(solver):
	readback=solver.rd.texture_get_data(solver.output,0).to_float32_array()

func sample_state():
	await RenderingServer.frame_post_draw
	var solver=g.flights.limbs
	readback=PackedFloat32Array()
	RenderingServer.call_on_render_thread(sample_gpu.bind(solver))
	for t in 5:
		if not readback.is_empty():break
		await process_frame
	return readback

func verify_joints():
	var f=g.flights
	check("GPU solver",f.limbs.active)
	if not f.limbs.active:return
	var data=await sample_state()
	await ticks(13)
	var later=await sample_state()
	if data.size()!=775*64 or later.size()!=data.size():
		check("GPU data",false,data.size())
		return
	var changed=0
	var count=0
	var norm_error=0.
	var max_shift=0.
	var left_right=0
	for z in f.flying:
		var row=z.skin_id*64
		if absf(later[row]-later[row+16])>.02:left_right+=1
		for b in 8:
			var i=row+b*8
			var q=Quaternion(later[i],later[i+1],later[i+2],later[i+3])
			var before=Quaternion(data[i],data[i+1],data[i+2],data[i+3])
			if not q.is_finite():
				check("finite",false,i)
				return
			norm_error=maxf(norm_error,absf(q.length()-1.))
			max_shift=maxf(max_shift,Vector3(later[i+4],later[i+5],later[i+6]).length())
			if absf(before.dot(q))<.9998:changed+=1
			count+=1
	check("dynamic bones",changed>count*.7 and norm_error<.001 and max_shift<4.,[changed,count,norm_error,max_shift])
	check("asymmetry",left_right>f.flying.size()*.7,[left_right,f.flying.size()])
	await ticks(35)
	var contact=await sample_state()
	var below=0
	var worst=0.
	var total=0
	for z in f.flying:
		if z.flat<.13:continue
		for b in 8:
			var clear=contact[z.skin_id*64+b*8+7]
			if clear<-.025:below+=1
			worst=minf(worst,clear)
			total+=1
	check("ground",total>0 and below==0 and worst>-.003,[below,total,worst])

func controlled():
	await boot(false)
	g.set_physics_process(false)
	var c=g.crowd
	var f=g.flights
	var state=g.blast.dice.state
	f.motion_rng.seed=99671
	for i in 96:
		actor(i,Vector3(0,0,12))
		c.velocity[i]=Vector3.ZERO
		c.walk[i]=0.
		c.heading[i]=0.
		f.launch(c,i,Vector3.FORWARD,6.,0.,true)
	var sample=f.flying.duplicate()
	var times=[]
	var gains=[]
	var spins=[]
	var skips=0
	var low=0
	var high=0
	for z in sample:
		gains.append(z.up)
		spins.append(z.spin_rate)
		if z.up<1.2:low+=1
		if z.up>3.2:high+=1
	for i in 184:
		var landed=f.landed
		f.step(1./60.,true)
		if f.landed>landed:times.append(i+1)
	for z in sample:
		if z.rebounds>0:skips+=1
	check("independent random",g.blast.dice.state==state)
	check("height spread",low>3 and high>3,[low,high,gains.min(),gains.max()])
	check("both directions",spins.min()<-1. and spins.max()>1.,[spins.min(),spins.max()])
	check("landing spread",times.size()>12,[times.size(),times.front(),times.back()])
	check("contact variation",skips>0 and skips<96,skips)
	check("all released",f.landed==96 and f.flying.is_empty(),f.landed)
	var dirs=[]
	for speed in [-1.,1.]:
		f.motion_rng.seed=1234
		c.velocity[0]=Vector3.RIGHT*speed
		actor(0,Vector3(0,0,12))
		f.launch(c,0,Vector3.FORWARD,6.,0.,true)
		dirs.append(f.flying[-1].d.x)
	check("movement transfers",dirs[1]-dirs[0]>.12,dirs)

func run():
	set_meta("recorded_keys",{})
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	if headless:
		await controlled()
	else:
		await boot(true)
		await ticks(28)
		g.flights.motion_rng.seed=4321
		fire_click()
		await ticks(21)
		await snap("fall_mid")
		await verify_joints()
		await snap("fall_end")
		await ticks(135)
		check("released",g.flights.flying.is_empty())
		await boot(true)
		await ticks(55)
		begin("falls_rush")
		fire_click()
		await ticks(188)
		finish()
		check("playable group",g.flights.launched>100 and g.flights.launched==g.flights.landed and g.flights.flying.is_empty(),g.flights.launched)
		await boot(true)
		await ticks(20)
		for src in [g.crowd,g.wave]:
			for i in src.pos.size():src.pos[i]=Vector3((i%21-10)*.24,0,(int(i/21)-16)*.18)
		begin("falls_stress")
		var count=g.flights.area(g,Vector3(0,2.19,0),Vector3.FORWARD)
		await ticks(187)
		finish()
		check("stress",count==775 and g.flights.landed==775 and g.flights.flying.is_empty(),[count,g.flights.landed])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)