extends SceneTree
func _initialize():
	call_deferred("run")

func hold(k:Key,state:bool):
	var e=InputEventKey.new()
	e.device=61
	e.keycode=k
	e.physical_keycode=k
	e.pressed=state
	get_meta("recorded_keys")[k]=state
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g=current_scene
	await physics_frame
	g.crowd.toggle()
	g.tank.position=Vector3(0,0,42)
	g.mouse_active=false
	var report=FileAccess.open("res://_qa/"+OS.get_cmdline_user_args()[0]+"_handling.csv",FileAccess.WRITE)
	report.store_line("phase,tick,speed,measured,z,yaw,pitch,roll,upper")
	for phase in ["start","coast","reverse","brake","pivot","settle","pan"]:
		var n=550
		if phase=="start": hold(KEY_W,true)
		if phase=="coast": hold(KEY_W,false)
		if phase=="reverse": hold(KEY_S,true)
		if phase=="brake": hold(KEY_S,false)
		if phase=="pivot":
			hold(KEY_A,true)
			n=60
		if phase=="settle":
			hold(KEY_A,false)
			n=90
		if phase=="pan":
			g.mouse_active=false
			g.tank.rotation.y=0
			g.turret.rotation.y=0
			n=420
		var z=g.tank.position.z
		var yaw=g.tank.rotation.y
		
		for i in n:
			await physics_frame
			if phase=="pan":
				g.turret.rotation.y=g.inertia.pan(g.turret.rotation.y,-PI/2,1.0/60)
			var az=wrapf(g.tank.rotation.y+g.turret.rotation.y,-PI,PI)
			report.store_csv_line(PackedStringArray([phase,i+1,g.speed,g.measured,g.tank.position.z,g.tank.rotation.y,g.tank_mesh.rotation.x,g.tank_mesh.rotation.z,az]))
			if (phase=="start" and g.speed>=9.999) or (phase=="reverse" and g.speed<=-4.199) or (phase in ["coast","brake"] and abs(g.speed)<.001) or (phase=="pan" and abs(az+PI/2)<.01) or i==n-1:
				print(phase," seconds ",(i+1)/60.0," dist ",z-g.tank.position.z," yaw ",rad_to_deg(g.tank.rotation.y-yaw)," az ",rad_to_deg(az)," mouse ",root.get_mouse_position())
				break
	report.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	quit()
