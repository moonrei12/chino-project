extends "res://tests/flight_check.gd"

func run():
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	if g.crowd.enabled:g.crowd.toggle()
	g.mouse_active=false
	if "clearroad" in OS.get_cmdline_user_args():
		place(Vector3(0.,0.,77.))
		g.turret.rotation.y=0.
		g.pan_target=0.
	await ticks(40)
	var v=g.view_panel
	var r=g.scene_fx.residue
	var film="capture" in OS.get_cmdline_user_args()
	check("player view",not g.road600 and v.values==v.saved and root.get_camera_3d()==g.camera,[v.values,root.size])
	if not film:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		begin("side_smoke_rush")
	var peak=0
	var pairs=0
	var max_err=0.
	var detached=false
	var trail=false
	var world_start=Vector3.ZERO
	print("FRAME ",Engine.get_process_frames())
	fire_click()
	for i in 216:
		await physics_frame
		if i==12:
			g.pointer_uv=Vector2(.1,.48)
			g.mouse_active=true
		if i==72:g.mouse_active=false
		var marker:Node3D=g.guide.visual_tip
		var sides=0
		for w in r.smoke:
			if w[7]==0.:
				if i>59 and w[2]==0.:trail=true
				continue
			if w[2]==0.:
				var local=marker.to_local(w[0])
				max_err=maxf(max_err,local.abs().distance_to(r.SIDE_ANCHOR))
				sides+=1
				if pairs==0 and sides==1:world_start=w[0]
			elif w[2]>.36 and world_start.distance_to(w[0])<.0001 and marker.global_position.distance_to(world_start)>.30:
				detached=true
		if sides==2:pairs+=1
		if sides==1:check("paired",false)
		peak=maxi(peak,r.smoke.size())
		if film and i in [5,15,30,56,98]:await snap(("roadside_" if "clearroad" in OS.get_cmdline_user_args() else "side_")+str(i))
	if not film:finish()
	check("both local origins",pairs>12 and max_err<.001,[pairs,max_err])
	check("world drift and front tail",detached and trail,[detached,trail])
	check("pool and fade",peak<r.COUNT and r.trail.visible_instance_count==0 and r.smoke.is_empty(),peak)
	check("same camera",v.values==v.saved and g.speed_label.is_visible_in_tree())
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
