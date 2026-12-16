extends "res://tests/p57_inputs.gd"

# Locate visible points on the actual walking model from the saved game camera.
func cursor_for(i:int,part:int)->Vector2:
	var pose:Transform3D=g.wave.harm.displayed[i]
	var center=pose*Vector3(0.,[1.61,1.12,1.17,.38][part],.08)
	var px=g.camera.unproject_position(center)
	var src=g.foot.position+Vector3.UP*(1.35+g.walker.position.y)
	for y in [0,-4,4,-8,8,-12,12,-16,16,-20,20]:
		for x in [0,4,-4,8,-8,12,-12,16,-16,20,-20,24,-24]:
			var at=px+Vector2(x,y)
			if not root.get_visible_rect().has_point(at):continue
			var start=g.camera.project_ray_origin(at)
			var ray=g.camera.project_ray_normal(at)
			var pick=g.officer.crowd_pick(start,ray,100.)
			if pick.get("index")!=i or pick.zone!=part:continue
			var delta=pick.point-src
			var block=g.surface_hits.pick(src,delta.normalized(),delta.length(),true,true)
			if block:continue
			var first=g.officer.crowd_pick(src,delta.normalized(),delta.length()+.12)
			if first.get("index")==i:return at
	return Vector2.INF

func run():
	var tag=OS.get_cmdline_user_args()[0]
	if headless:root.size=Vector2i(1920,1080)
	set_meta("recorded_keys",{})
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(60)
	var w=g.wave
	check("waiting",w!=null and not g.crowd.enabled)
	if w==null:
		quit(1)
		return
	await tap(KEY_F)
	await ticks(34)
	check("combat",g.on_foot and g.crowd.enabled and w.remaining==18,w.remaining)
	var previous=w.pos.duplicate()
	await tap(KEY_TAB)
	check("card",g.officer.crew.show_card and g.officer.crew.total()==355)
	await snap(tag+"_street")
	await tap(KEY_TAB)
	# Exclude the synchronous PNG capture and its catch-up frames from play timing.
	await ticks(20)
	begin(tag+"_moving")
	await ticks(120)
	finish()
	var moved=0
	var live=-1
	var px=Vector2.INF
	for i in w.capacity:
		if previous[i].distance_to(w.pos[i])<.2:continue
		moved+=1
		if live<0 and g.camera.is_position_in_frustum(w.pos[i]+Vector3.UP):
			px=cursor_for(i,0)
			if px!=Vector2.INF:live=i
	check("WAVE",moved>0 and live>=0,[moved,live])
	if live>=0:
		mouse(px,MOUSE_BUTTON_RIGHT,true)
		mouse(px,MOUSE_BUTTON_LEFT,true)
		await ticks(2)
		mouse(px,MOUSE_BUTTON_LEFT,false)
		check("moving_head",w.down[live]>0. and g.officer.last_zone==0,[w.remaining,g.officer.last_zone])
		await ticks(16)
		await snap(tag+"_hit")
		await ticks(18)
	# Isolate one moving walker at a time on an open stretch by the player.
	for j in w.capacity:
		w.down[j]=2.
		w.people.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
	begin(tag+"_combat")
	var expected=[[1,3,4,4],[1,2,3,3]]
	var actor=0
	var offset=Vector3.FORWARD*3.
	for mode in 2:
		await tap(KEY_1 if mode==0 else KEY_2)
		for part in 4:
			var i=actor
			actor+=1
			w.remaining=1
			w.down[i]=0.
			w.harm.hp[i]=100.
			w.harm.time[i]=0.
			w.pos[i]=g.foot.position+offset
			w.speed[i]=Vector3.ZERO
			w.facing[i]=0.
			await ticks(24)
			var tally=0
			var history=[]
			for shot in expected[mode][part]:
				px=cursor_for(i,part)
				if px==Vector2.INF:
					print("ZONES missing ",i," ",part," at ",w.pos[i])
					break
				var hits=g.officer.hits
				mouse(px,MOUSE_BUTTON_LEFT,true)
				await ticks(2)
				mouse(px,MOUSE_BUTTON_LEFT,false)
				history.append([g.officer.last_zone,w.harm.hp[i]])
				if hits+1!=g.officer.hits or g.officer.last_zone!=part or g.officer.last_actor!=i:break
				tally+=1
				if w.down[i]>0.:break
				await ticks(20)
			check("tally "+str(mode)+" "+str(part),tally==expected[mode][part] and w.remaining==0 and w.harm.hp[i]==0.,history)
	mouse(Vector2.ZERO,MOUSE_BUTTON_RIGHT,false)
	finish()
	var crew=g.officer.crew
	check("ammo_tally",crew.mags==[[0,13],[21,30,30]],str(crew.mags))
	await tap(KEY_1)
	var empty_shots=g.officer.shots[0]
	var screen=ground_target()
	mouse(screen,MOUSE_BUTTON_LEFT,true)
	await ticks(2)
	mouse(screen,MOUSE_BUTTON_LEFT,false)
	check("empty",g.officer.shots[0]==empty_shots)
	await tap(KEY_R)
	check("reload_clip",crew.reloading==0 and g.officer.overlay.current_animation=="pistol_reload")
	await tap(KEY_2)
	check("cancelled",crew.reloading==-1 and crew.mags[0]==[0,13])
	await tap(KEY_R)
	check("rifle_clip",crew.reloading==1 and g.officer.overlay.current_animation=="rifle_reload")
	mouse(screen,MOUSE_BUTTON_LEFT,true)
	await ticks(6)
	mouse(screen,MOUSE_BUTTON_LEFT,false)
	check("locked",crew.mags[1]==[21,30,30] and not g.surface_hits.held)
	await snap(tag+"_reload")
	await ticks(ceili(crew.reload_left*60.)+5)
	check("saved_partial",crew.mags[1]==[30,21,30],str(crew.mags))
	await tap(KEY_1)
	await tap(KEY_R)
	await ticks(ceili(crew.reload_left*60.)+4)
	check("pistol_full",crew.mags[0]==[13,0])
	w.down[0]=0.
	w.remaining=1
	w.harm.time[0]=0.
	w.harm.hp[0]=100.
	w.pos[0]=g.foot.position+Vector3(.4,0.,0.)
	await ticks(3)
	check("contact_hp",crew.hp==90,crew.hp)
	w.down[0]=2.
	await tap(KEY_F)
	check("return",not g.on_foot and crew.mags==[[13,0],[30,21,30]])
	await tap(KEY_F)
	check("persist",g.on_foot and crew.hp==90 and crew.mags==[[13,0],[30,21,30]])
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
