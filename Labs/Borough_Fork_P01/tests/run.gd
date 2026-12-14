extends SceneTree
var g
var out="res://_qa/"
var headless=DisplayServer.get_name()=="headless"
var failures=0
var recording=false
var frames=[]
var last=0
var phase=""

func begin(tag):
	phase=tag
	frames.clear()
	last=Time.get_ticks_usec()
	recording=not headless

func _process(_dt):
	if recording:
		var now=Time.get_ticks_usec()
		var rid=root.get_viewport_rid()
		frames.append([(now-last)*0.001,RenderingServer.viewport_get_measured_render_time_cpu(rid),RenderingServer.viewport_get_measured_render_time_gpu(rid),Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),OS.get_static_memory_usage()/1048576.0,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.0,g.crowd.active_count+(g.wave.remaining if g.wave and g.crowd.enabled else 0)])
		last=now
	return false

func finish():
	recording=false
	if headless: return
	var f=FileAccess.open(out+phase+".csv",FileAccess.WRITE)
	f.store_line("wall_ms,render_cpu_ms,render_gpu_ms,physics_ms,draw_calls,static_mib,video_mib,active_ai")
	for row in frames:
		f.store_csv_line(PackedStringArray(row))
	f.close()


func _initialize():
	call_deferred("run")

func key(code,down=true):
	var e=InputEventKey.new()
	e.device=61
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	get_meta("recorded_keys")[code]=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func ticks(n):
	for i in n:
		await physics_frame

func tap(code):
	key(code)
	await ticks(2)
	key(code,false)
	await ticks(2)

func check(label,ok,detail=""):
	print("CHECK ",label," ",ok," ",detail)
	if not ok:
		failures+=1

func snap(name):
	if not headless:
		await RenderingServer.frame_post_draw
		check(name,root.get_texture().get_image().save_png(out+name+".png")==OK)
		await physics_frame

func reset():
	await tap(KEY_R)
	for i in 120:
		if current_scene!=null: break
		await process_frame
	g=current_scene
	await ticks(5)

func run():
	set_meta("recorded_keys",{})
	root.title="Lab 19.1 | Automated QA"
	var args=OS.get_cmdline_user_args()
	if args.size(): out+=args[0]+"_"
	print("PID ",OS.get_process_id())
	print("Lab ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_user_data_dir())
	get_root().get_tree().set_meta("breakthrough",false)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(15)
	if not headless:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	if "view" in args:
		await tap(KEY_Z)
		await ticks(105)
		g.mouse_active=false
		g.turret.rotation.y=0.84
		await ticks(3)
		await snap("junction")
		await tap(KEY_Z)
		await ticks(35)
		await snap("crowd")
	if "stress" in args:
		await reset()
		for i in 115:
			var a=TAU*(i%23)/23.0
			var r=4.1+int(i/23)*1.15
			g.crowd.pos[i]=Vector3(cos(a)*r,0,sin(a)*r)
		await ticks(40)
		await snap("population")
		await ticks(45)
		begin("stress")
		var least=115
		for j in 420:
			await physics_frame
			least=mini(least,g.crowd.active_count)
		finish()
		check("115 active",least==115 and g.crowd.people.visible_instance_count==115,least)
		var overlaps=0
		for p in g.crowd.pos:
			var loc=g.tank.to_local(p)
			if absf(loc.x)<1.825 and absf(loc.z)<2.975: overlaps+=1
			for car in g.crowd.parked:
				var q=car.node.to_local(p)
				if absf(q.x)<car.width and absf(q.z)<car.length: overlaps+=1
		check("crowd clearance",overlaps==0,overlaps)
		await snap("dense")
	if "bench" in args:
		for active in [true,false]:
			await reset()
			if not active: await tap(KEY_Z)
			await ticks(115)
			begin("on" if active else "off")
			await tap(KEY_F6)
			check("start",g.bench and g.crowd.enabled==active)
			for i in 640:
				if not g.bench: break
				await physics_frame
			finish()
			check("30",g.bench_hit==30 and g.bench_min>=0.99 and g.tank.position.z<=-23 and g.bench_elapsed<=10,[g.bench_min,g.bench_elapsed])
			await ticks(15)
			if active: check("moving crowd contact",g.crowd.counts().x<100,g.crowd.counts())
			await snap("on" if active else "off")
			var trace="travel_%s.csv"%str(active)
			DirAccess.copy_absolute(ProjectSettings.globalize_path("user://"+trace),ProjectSettings.globalize_path(out+trace))
		DirAccess.copy_absolute(ProjectSettings.globalize_path("user://benchmark.csv"),ProjectSettings.globalize_path(out+"benchmark.csv"))
	if "detail" in args: await detail()
	if "test" in args: await test()
	if "courses" in args: await courses()
	if "wave" in args: await breakthrough()
	current_scene.queue_free()
	await process_frame
	# Give the asynchronous mixer time to retire both looping streams.
	OS.delay_msec(220)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func place(p,yaw=0.0,v=0.0):
	g.tank.transform=Transform3D(Basis(Vector3.UP,yaw),p)
	g.tank.reset_physics_interpolation()
	g.reset_motion()
	g.speed=v

func test():
	await reset()
	check("masks",g.tank.collision_mask==11 and g.foot.collision_mask==3)
	for side in [-1,1]:
		for reverse in [false,true]:
			var yaw=0.42*side
			var axis=Basis(Vector3.UP,yaw)
			var start=Vector3(0,0,38)
			var d=1 if reverse else -1
			var v=4.2 if reverse else 10.0
			place(start,yaw,-v*d)
			var n=g.props.size()
			for j in 6:
				g._add_prop("crate",start+axis*Vector3(2.1*side,0,d*(3.8+j*0.72)),yaw+0.6)
			var code=KEY_S if reverse else KEY_W
			key(code)
			var ratio=1.0
			var lateral=0.0
			for i in (86 if reverse else 38):
				var p=g.tank.position
				await physics_frame
				var delta=axis.inverse()*(g.tank.position-p)
				ratio=minf(ratio,delta.z*d*60/v)
				lateral=maxf(lateral,absf(delta.x))
			key(code,false)
			var hit=0
			for prop in g.props.slice(n):
				if prop.hit: hit+=1
			check("T03 side %s reverse %s"%[side,reverse],hit==6 and ratio>=0.99 and lateral<0.0001,[hit,ratio,lateral])
			if side==1 and not reverse: await snap("side")
	place(Vector3(0,0,32))
	g._add_prop("cone",Vector3(2.8,0,34),0)
	key(KEY_A)
	await ticks(53)
	key(KEY_A,false)
	check("pivot",g.props.back().hit and g.tank.position.distance_to(Vector3(0,0,32))<0.001,g.tank.rotation.y)
	place(Vector3(10.1,0,22))
	key(KEY_A)
	await ticks(38)
	key(KEY_A,false)
	check("solid pivot",absf(g.tank.rotation.y)<0.05 and absf(g.tank.position.x-10.1)<0.001,g.tank.transform)
	await tap(KEY_F)
	check("safe exit",g.on_foot and g.foot.position.x<10.1,g.foot.position)
	await tap(KEY_F)
	for prop in g.props:
		if not prop.rule.climb: continue
		# T04 uses the low entry end. The SUV has a tall tailgate.
		var entry_sign=-1. if prop.node.get_meta("crush_type")=="suv" else 1.
		var b=Basis(Vector3.UP,prop.yaw)
		var before=g.crush_count
		# Isolate car recovery from the new heavy roadblock. test_lane_probe covers both in sequence.
		if before==0:
			prop.origin+=b.z*12.0
			prop.node.position=prop.origin
			prop.profile.form.body.transform=prop.node.transform
			prop.node.reset_physics_interpolation()
		place(prop.origin+b.z*(prop.length+3.45)*entry_sign,prop.yaw+(PI if entry_sign<0. else 0.),10)
		key(KEY_W)
		var minimum=10.0
		var recovery=0
		var falling=0
		var last_speed=10.0
		var max_drop=0.0
		var measured_min=10.0
		for i in 260:
			await physics_frame
			minimum=minf(g.speed,minimum)
			measured_min=minf(measured_min,g.measured)
			if last_speed-g.speed>.0001: falling+=1
			max_drop=maxf(max_drop,last_speed-g.speed)
			last_speed=g.speed
			if prop.hit and prop.profile.all_flat and prop.age>.65 and g.speed>=9.999 and g.measured>9.95:
				recovery=i
				break
		key(KEY_W,false)
		check("deform",not prop.deform.is_empty())
		var bus=prop.kind=="bus"
		var work=prop.profile.specific_work
		check("work",work>0 and prop.profile.pushed>0,[work,prop.profile.pushed])
		check("sustained resistance",falling>=16 and max_drop<.11 and absf(measured_min-minimum)<.01,[falling,max_drop,measured_min])
		check("T04 "+str(prop.origin),prop.hit and g.crush_count==before+1 and minimum>(6.0 if bus else 8.) and minimum<(9.35 if bus else 9.92) and prop.node.scale==Vector3.ONE and prop.profile.peak>.95 and prop.deform[0].get_blend_shape_count()==2*prop.profile.depth.size() and recovery>0 and g.measured>9.95,[minimum,prop.profile.peak,g.measured,recovery])
		await snap("crush"+str(before))
	await reset()
	var cell=g.crowd.index(g.crowd.cell(Vector3(11,0,-21)))
	check("grid before",g.crowd.blocked[cell]==1)
	g._damage_wall(3,1,Vector3(10.5,1.8,-25))
	check("fracture",g.walls[3].cracks.visible and not g.walls[3].broken and g.walls[3].body.collision_layer!=0)
	place(Vector3(6.9,0,-21),-PI/2,10)
	key(KEY_W)
	await ticks(16)
	key(KEY_W,false)
	check("T05 impact",g.wall_count>=1,g.wall_count)
	for id in range(3,8):
		place(Vector3(0,0,-31+id*2),-PI/2)
		g.turret.rotation.y=0.0
		g._fire()
		await ticks(7)
	for id in range(3,8): check("T05 segment "+str(id),g.walls[id].broken)
	place(Vector3(5,0,-21),-PI/2,10)
	key(KEY_W)
	await ticks(62)
	key(KEY_W,false)
	check("core",absf(g.tank.position.x-10.025)<0.02 and g.measured<0.01,[g.tank.position,g.measured])
	await snap("wall")
	check("grid after",not g.dirty_grid and g.crowd.blocked[cell]==0)
	var edge_count=0
	for w in g.walls:
		if w.broken:
			for lip in w.edges:
				if lip.is_visible_in_tree(): edge_count+=1
	check("end caps",edge_count==2,edge_count)
	if not headless:
		var cam=Camera3D.new()
		g.add_child(cam)
		cam.position=Vector3(.2,8.2,-15.2)
		cam.look_at(Vector3(11.7,3,-21))
		cam.fov=50
		cam.current=true
		await ticks(8)
		await snap("section")
		g.camera.current=true
		cam.queue_free()
	var previous_walls=g.wall_count
	for j in 4:
		g.turret.rotation.y=0.0
		g._fire()
		await ticks(2)
	check("depth limit",previous_walls==g.wall_count and g.wall_count>=5 and not g.walls[0].broken and not g.walls[9].broken,[previous_walls,g.wall_count])
	place(Vector3(-6,0,20),PI/2,10)
	key(KEY_W)
	await ticks(38)
	key(KEY_W,false)
	check("gate",g.tank.position.x>-8 and g.measured<0.01,g.tank.position)
	place(Vector3(-7,0,20),PI)
	await tap(KEY_F)
	key(KEY_A)
	await ticks(92)
	key(KEY_A,false)
	check("T06 interior",g.on_foot and g.foot.position.x < -15 and g.roof.cast_shadow==3 and g.room_light.visible and g.room_light.shadow_enabled and g.sun.shadow_enabled,g.foot.position)
	await snap("room")
	check("shadow mode",g.roof.visible and g.roof.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and g.wall_count==previous_walls)
	key(KEY_D)
	await ticks(92)
	key(KEY_D,false)
	check("T06 outside",g.foot.position.x>-11 and g.roof.cast_shadow==1,g.foot.position)
	await tap(KEY_F)
	check("remount",not g.on_foot)
	await reset()
	place(Vector3(-1,0,17),PI/2)
	await tap(KEY_N)
	for i in range(100,115):
		g.crowd.pos[i]=Vector3(-15-(i%5)*1.8,0,17+int((i-100)/5)*2)
	await ticks(125)
	begin("night")
	var peak=0
	for i in 360:
		if i%36==0:
			g.turret.rotation.y=0
			g._fire()
		peak=maxi(peak,g.fragments.size())
		await physics_frame
	finish()
	check("T07",g.night and g.crowd.enabled and peak>0 and peak<=72,[peak,g.crowd.counts()])
	g.turret.rotation.y=0
	g._fire()
	await ticks(2)
	await snap("night")
	g._burst(g.tank.position,100,Color.WHITE)
	check("cap",g.fragments.size()==72)
	await ticks(80)
	check("pool",g.fragments.is_empty() and g.pool.size()==72)


func breakthrough():
	await tap(KEY_H)
	await ticks(35)
	g=current_scene
	check("wave spawn",g.wave!=null and g.wave.remaining==660 and g.wave.people.instance_count==660)
	var seen=g.wave.count_in_view(g.camera)
	check("600 on camera",seen>=600,[seen,g.on_screen])
	await snap("front")
	await ticks(50)
	begin("packed")
	for i in 240: await physics_frame
	finish()
	seen=g.wave.count_in_view(g.camera)
	check("idle clearance",g.wave.remaining==660 and seen>=600,[seen,g.on_screen])
	await snap("waiting")
	# Let the renderer finish screenshot readback and catch up before the W trial.
	await ticks(45)
	key(KEY_W)
	var floor_ratio=1.0
	var peak_speed=0.0
	var track_data=[]
	var from_z=g.tank.position.z
	# Check all 7 original seconds against a free-lane controller, then
	# allow another half second for the revised acceleration ramp to pass 40 m.
	var free=g.Motion.new(g.inertia.mass_kg)
	var ref_speed=0.
	var delta_peak=0.
	begin("rush")
	for i in 450:
		var old_z=g.tank.position.z
		await physics_frame
		var actual=(old_z-g.tank.position.z)*60
		peak_speed=maxf(peak_speed,actual)
		ref_speed=free.advance(ref_speed,10.,1.,0.,1./60.)
		delta_peak=maxf(delta_peak,absf(actual-ref_speed))
		if i==419: print("7s distance ",from_z-g.tank.position.z)
		if i>=420: floor_ratio=minf(floor_ratio,actual/10)
		track_data.append([i+1,actual,g.speed,g.wave.remaining,g.tank.position.z,g.inertia.spring.x])
	finish()
	key(KEY_W,false)
	check("free lane speed profile",delta_peak<.001,delta_peak)
	check("W breakthrough",from_z-g.tank.position.z>40 and floor_ratio>=.99 and g.wave.remaining<610,[from_z-g.tank.position.z,floor_ratio,g.wave.remaining])
	var f=FileAccess.open(out+"rush_ticks.csv",FileAccess.WRITE)
	f.store_line("tick,actual_mps,state_mps,horde_remaining,z,pitch")
	for record in track_data: f.store_csv_line(PackedStringArray(record))
	f.close()
	var before=g.tank.position.z
	key(KEY_SPACE)
	var stop=0
	for i in 210:
		await physics_frame
		if absf(g.speed)<.001:
			stop=i+1
			break
	key(KEY_SPACE,false)
	check("service brake",stop>40 and stop<160 and g.tank.position.z>-46,[stop/60.0,before-g.tank.position.z])
	await tap(KEY_H)
	await ticks(25)
	g=current_scene
	await tap(KEY_F6)
	while g.bench: await physics_frame
	check("F6 + 660",g.bench_hit==30 and g.bench_min>=.99 and g.wave.remaining<630,[g.bench_hit,g.bench_min,g.wave.remaining])
	await ticks(17)
	await snap("wave_end")
	await tap(KEY_H)
	await ticks(35)
	g=current_scene
	key(KEY_W)
	await ticks(185)
	await snap("crossing")
	key(KEY_W,false)
	await tap(KEY_Z)
	check("Z wave",not g.wave.group.visible and not g.crowd.enabled)
	await tap(KEY_Z)
	check("Z restored",g.wave.group.visible and g.crowd.enabled)
 
func inspect_car(center,rev,label):
	if headless: return
	g.tank_mesh.hide()
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.position=center+Vector3(-6 if rev else 6,7,6)*(1.45 if rev else .8)
	cam.look_at(center+Vector3.UP*.8)
	cam.fov=40
	cam.current=true
	await ticks(9)
	await snap(label)
	g.camera.current=true
	g.tank_mesh.show()
	cam.queue_free()

func detail():
	for kind in ["car"]:
		await reset()
		g.mouse_active=false
		var car
		for p in g.props:
			if p.kind==kind:
				car=p
				break
		# Keep the adjacent ambulance out of the single-vehicle lane.
		for p in g.props:
			if p!=car and p.kind in ["car","bus"]: p.node.hide()
		var center=Vector3(0,0,29)
		car.origin=center
		car.yaw=0.0
		car.node.transform=Transform3D(Basis.IDENTITY,center)
		car.node.reset_physics_interpolation()
		var rev=kind=="bus"
		var sign_z=-1 if rev else 1
		var x=-2.04 if rev else 2.04
		var start=center+Vector3(x,0,sign_z*(car.length+3.38))
		place(start,0,0)
		await inspect_car(center,rev,kind+"_intact")
		place(start,0,-4.2 if rev else 10.0)
		var drive=KEY_S if rev else KEY_W
		key(drive)
		var roll=0.0
		var branch=0 if rev else 1
		var cf=car.profile
		var stops=0
		for i in (252 if rev else 78):
			await physics_frame
			if g.measured<2: stops+=1
			roll=maxf(roll,absf(g.inertia.spring.z))
			if i==(28 if rev else 16):
				var front=0 if rev else cf.depth.size()-2
				var back=cf.depth.size()-2-front
				check(kind+" leading edge",cf.depth[front+branch]>.3 and cf.depth[back+branch]==0,cf.depth)
		key(drive,false)
		var good=true
		for i in cf.rows:
			if cf.depth[i*2+branch]<.95 or cf.depth[i*2+1-branch]>.02: good=false
		check(kind+" unilateral",good and stops==0 and roll>.01 and roll<.09,[cf.depth,roll,stops])
		place(center+Vector3(4,0,7))
		await ticks(8)
		if not headless:
			g.tank_mesh.hide()
			var cam=Camera3D.new()
			g.add_child(cam)
			cam.position=center+Vector3(-6 if rev else 6,7,6)*(1.45 if rev else .8)
			cam.look_at(center+Vector3.UP*.8)
			cam.fov=40
			cam.current=true
			await ticks(10)
			await snap(kind+"_partial")
			g.camera.current=true
			g.tank_mesh.show()
			cam.queue_free()
		# First retrace the same strip. Then press the previously untouched flank.
		var before=cf.specific_work
		place(start,0,-4.2 if rev else 10.0)
		key(drive)
		var least=1.0
		for tick in (252 if rev else 78):
			var old_z=g.tank.position.z
			await physics_frame
			least=minf(least,absf(old_z-g.tank.position.z)*60./(4.2 if rev else 10.))
		key(drive,false)
		check(kind+" retrace",least>.99 and cf.specific_work-before<.025,[least,cf.specific_work-before])
		place(center+Vector3(0,0,car.length+3.45),0,10)
		key(KEY_W)
		var ratio=1.0
		for i in (110 if rev else 77):
			var z=g.tank.position.z
			await physics_frame
			ratio=minf(ratio,(z-g.tank.position.z)*6)
		key(KEY_W,false)
		check(kind+" second pass",ratio>.60 and ratio<.999 and cf.specific_work>before+.2 and g.crush_count==1 and Array(cf.depth).min()>.95,[ratio,g.crush_count,cf.depth])
		check(kind+" glass",not cf.broken_glass.has(false))
		place(center+Vector3(0,0,car.length+3.45),0,10)
		key(KEY_W)
		var flat_min=1.0
		for tick in (114 if rev else 78):
			var old_z=g.tank.position.z
			await physics_frame
			flat_min=minf(flat_min,(old_z-g.tank.position.z)*6)
		key(KEY_W,false)
		check(kind+" flattened pass",flat_min>.99,flat_min)
		place(center+Vector3(4,0,7))
		await ticks(18)
		await inspect_car(center,rev,kind+"_flat")

func courses():
	for k in [KEY_F7,KEY_F8,KEY_F9]:
		await tap(k)
		await ticks(20)
		g=current_scene
		if k==KEY_F7 and "capture_side" in OS.get_cmdline_user_args():
			await tap(KEY_C)
			check("loaded side",g.inspect_side and g.camera.position.x<g.tank.position.x)
		begin("course"+str(k))
		key(KEY_W)
		if k==KEY_F7 and "capture_side" in OS.get_cmdline_user_args():
			await ticks(207)
			await snap("loaded")
			await ticks(148)
		else: await ticks(355)
		if k==KEY_F7:
			check("moving through at 355",g.measured>3.0 and g.crush_count==1,[g.measured,g.tank.position])
			await ticks(30)
		if k==KEY_F8:
			check("bus displaced then stopped",g.measured<.001 and g.coaches[0].slides>.1 and g.coaches[0].damage>.01 and not g._overlap(g.coaches[0].p,g.coaches[0].p.origin-g.tank.position,g.tank.rotation.y,-.01) and g.blocked_impacts==1,[g.measured,g.tank.position,g.blocked_impacts])
			await ticks(30)
		finish()
		key(KEY_W,false)
		if k==KEY_F8:
			check("bus stays solid",g.wrecks.is_empty() and g.crush_count==0 and g.measured<.001 and g.stance.top==0.)
		elif k==KEY_F7:
			check("shortcut car",g.wrecks.size()==1 and g.wrecks[0].kind=="car" and g.tank.position.z<6.5,[g.wrecks.size(),g.tank.position])
		else:
			var expected=3.*minf(1.,g.facades.last_speed/g.common.facade_full_speed)
			var actual=g.tank.position.x+g.common.half_size().y-10.
			check("shortcut wall",g.wall_count>=3 and g.measured<.01 and actual>0. and actual<=3. and absf(actual-expected)<.02,[g.wall_count,actual,expected])
		await snap("shortcut_"+str(k))
	await reset()
	check("course reset",not g.diagnostic and g.wrecks.size()==0 and g.wall_count==0)
	await tap(KEY_V)
	await tap(KEY_M)
	await ticks(60)
	check("audio fade",g.motors.motor.volume_linear<.001 and g.motors.strain.volume_linear<.001 and g.motors.road.volume_linear<.001)
	await snap("steep")
	await tap(KEY_M)
	await ticks(30)
	check("motor restored",g.motors.motor.volume_linear>.15)
	if headless: return
	# Fixed indoor QA camera below roof. Preserve lamp, sun and camera transform.
	g.set_physics_process(false)
	g.crowd.toggle()
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.position=Vector3(-14.4,2.23,20)
	cam.look_at(Vector3(-20,.52,20))
	cam.fov=61
	cam.current=true
	var lum=[]
	for mode in [1,3,0]:
		g.roof.cast_shadow=mode
		await ticks(28)
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(out+"interior_"+str(mode)+".png")
		var total=0.
		for j in range(400,900,5):
			for i in range(560,1360,5): total+=im.get_pixel(i,j).get_luminance()
		lum.append(total/16000.)
	check("roof luma",absf(lum[0]-lum[1])<.015 and lum[2]>lum[1]+.02,lum)
	g.roof.cast_shadow=1
	g.camera.current=true
	cam.queue_free()
	g.set_physics_process(true)
