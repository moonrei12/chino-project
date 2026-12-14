extends "res://tests/run.gd"
const Swarm=preload("res://scripts/fork_swarm.gd")
func run():
	var args=OS.get_cmdline_user_args()
	var tag=args[1]
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var sizes=[600] if "heavy" in args else [0,115,600]
	for count in sizes:
		if has_meta("recorded_keys"):remove_meta("recorded_keys")
		change_scene_to_file("res://fork.tscn")
		await scene_changed
		set_meta("recorded_keys",{})
		g=current_scene
		g.mouse_active=false
		var a=g.get_node("Apex")
		var id=a.facade_ids[1]
		var face=g.facades.faces[id]
		var p=face.bays[4].at-face.n*6.6
		g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-face.n.x,-face.n.z)),p)
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		var start=Time.get_ticks_usec()
		if count:
			if not Swarm.spawn(g,count):
				quit(1)
				return
		print("SPAWN ",count," ms ",(Time.get_ticks_usec()-start)*.001," cam ",g.view_panel.values," tank ",p)
		await ticks(63)
		check("clear",g._clear(g.tank,g.hull_col,g.tank.transform))
		for phase_name in ["intact","burst","settled"]:
			var label="p02_"+tag+"_"+str(count)+"_"+phase_name
			var times=[]
			var views=[]
			begin(label)
			for tick in 210:
				if phase_name=="burst" and tick in [10,50,90,130]:
					var j=[10,50,90,130].find(tick)
					var us=Time.get_ticks_usec()
					for k in [j*2,j*2+1]:g.facades.open(id,k,3.)
					times.append([(Time.get_ticks_usec()-us)*.001,frames.size()])
				if count and tick%30==0:views.append(g.wave.count_in_view(g.camera))
				await physics_frame
			finish()
			print("RESULT ",label," alive ",g.wave.remaining if count else 0," frustum ",views," cuts ",a.debris.piles.size()," events(ms,frame) ",times," primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			if phase_name=="burst":
				check("eight openings",a.debris.piles.size()==8)
				await ticks(120)
			if phase_name=="settled":
				check("stable",a.debris.piles.size()==8 and g.tank.position.distance_to(p)<.02 and (not count or g.wave.remaining==count))
				if count!=115:await snap(label)
			if count==0 and phase_name=="intact":await snap(label)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
