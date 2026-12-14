extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	set_meta("lab_course",0)
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var photos="photos" in OS.get_cmdline_user_args()
	var prior=-1.
	for which in ["crawl","slow","mid","fast","shop","east","rear"]:
		await boot(false)
		g.crowd.toggle()
		await ticks(35)
		var v:float={"crawl":.7,"slow":2.8,"mid":5.4}.get(which,9.6)
		var at=Vector3(10,0,-21)
		var n=Vector3.RIGHT
		if which=="shop":at=Vector3(12,0,18)
		if which=="east":at=Vector3(-12,0,72);n=Vector3.LEFT
		if which=="rear":at=Vector3(22,0,11);n=Vector3.BACK
		var dir=-1. if which=="rear" else 1.
		var yaw=atan2(-n.x*dir,-n.z*dir)
		place(at-n*3.008,yaw)
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		# Let the new camera settle before timing the first physical contact.
		await ticks(25)
		g.speed=v*dir
		var cmd=KEY_W if dir>0 else KEY_S
		key(cmd)
		var depth=0.
		var peak=0.
		var hit=false
		var minimum=0.
		var below={}
		var settled=0
		var dropped=0
		var touched_ground=0
		var pile=g.concrete.pieces
		if not photos and which in ["fast","shop"]:begin("breach3_"+which+"_rush")
		for i in 185:
			await physics_frame
			depth=2.975+(g.tank.position-at).dot(n)
			peak=maxf(peak,depth)
			if i%4==0:
				for b in pile.pool:
					if not b.visible or not b.get_meta("masonry",false):continue
					var q=g.tank.to_local(b.position)
					if absf(q.x)<1.2 and absf(q.z)<2.92 and b.position.y<.48:below[b]=true
					minimum=minf(minimum,b.bottom(b.transform))
			if photos and i==19 and which in ["fast","shop"]:await snap("shell_"+which+"_fall")
			if photos and i==117 and which in ["fast","shop","east"]:await snap("shell_"+which+"_rest")
		if not photos and which in ["fast","shop"]:finish()
		key(cmd,false)
		for b in pile.pool:
			if b.visible and b.get_meta("masonry",false):
				if b.position.y<.4:settled+=1
				if b.born.y>2. and b.position.y<.4:dropped+=1
				if b.get_meta("touched",false) and b.position.y<.4:touched_ground+=1
		var f=g.facades
		var reference_speed=f.last_speed
		var expected=3.*clampf(reference_speed/g.common.facade_full_speed,0.,1.)
		check(which,absf(depth-expected)<.04 and peak<=3.012 and g.measured<.01 and (depth>prior if which in ["slow","mid","fast"] else true),[reference_speed,expected,depth,peak,f.cut_count,g.measured])
		if which!="crawl":
			check("gravity "+which,settled>=4 and dropped>2 and minimum>-.04,[pile.facade_count,pile.touches,settled,dropped,touched_ground,below.size(),minimum])
			if which=="fast":check("secondary contacts",touched_ground>=1 and below.size()>=1)
		prior=depth
		key(KEY_S if dir>0 else KEY_W)
		await ticks(47)
		key(KEY_S if dir>0 else KEY_W,false)
		check("back out",2.975+(g.tank.position-at).dot(n)<depth-.15,g.tank.position)
		if photos and which in ["fast","shop"]:
			g.set_physics_process(false)
			g.hud.get_parent().visible=false
			g.cover.enabled=false
			for k in 25:g.cover.step(g,1./60.)
			g.camera.position=at+Vector3(-7.,5.6,4.)
			g.camera.fov=45.
			g.camera.look_at(at+Vector3(.4,1.1,0.))
			g.camera.reset_physics_interpolation()
			await ticks(6)
			await snap("shell_"+which+"_close")
			var cam=g.camera.global_transform
			g.set_physics_process(true)
			key(KEY_S)
			await ticks(218)
			key(KEY_S,false)
			g.set_physics_process(false)
			g.camera.global_transform=cam
			g.camera.reset_physics_interpolation()
			await ticks(20)
			await snap("shell_"+which+"_opening")
			g.set_physics_process(true)
	await boot(false)
	var e=InputEventKey.new()
	e.device=61
	e.physical_keycode=KEY_F9
	e.pressed=true
	e.shift_pressed=true
	g._unhandled_input(e)
	await scene_changed
	g=current_scene
	await ticks(10)
	key(KEY_W)
	await ticks(188)
	key(KEY_W,false)
	check("high speed shortcut",g.facades.last_depth==3. and absf(g.tank.position.x-10.025)<.02,[g.tank.position,g.facades.last_speed,g.facades.last_depth])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
