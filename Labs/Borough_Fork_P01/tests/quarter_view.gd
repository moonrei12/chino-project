extends "res://tests/run.gd"

func verify_view(label):
	var pitch=rad_to_deg(asin(g.camera.global_basis.z.y))
	var visible=g.camera.is_position_in_frustum(g.tank.global_position+Vector3.UP)
	check(label,visible and not g.inspect_side and g.camera.fov==33 and pitch>49 and pitch<65 and absf(g.camera.global_basis.z.x)>.09,pitch)

func change_course(k,expected):
	await tap(k)
	for i in 120:
		if current_scene!=null and current_scene!=g: break
		await process_frame
	g=current_scene
	await ticks(8)
	check("course",get_meta("lab_course",0)==expected,get_meta("lab_course",0))
	verify_view("view "+str(expected))

func run():
	set_meta("recorded_keys",{})
	root.title="Lab 19.1 | Quarter view QA"
	print(Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(45)
	check("balance launch",g.balance.course==21,g.balance.course)
	verify_view("launch")
	await snap("quarter_start")
	await ticks(25)
	key(KEY_W)
	begin("quarter191_on")
	await ticks(175)
	finish()
	key(KEY_W,false)
	verify_view("driving")
	await snap("quarter_drive")
	var fixed=g.camera.basis
	await tap(KEY_C)
	await tap(KEY_V)
	await ticks(26)
	check("fixed camera",fixed.is_equal_approx(g.camera.basis) and g.camera.fov==33)
	verify_view("locked")
	for n in [2,3,4,5,6,1]:
		await change_course(KEY_1+n-1,20+n)
	for n in [1,2,4,7]:
		await change_course(KEY_F1+n-1,n)
	for code in [11,12,14]:
		set_meta("lab_course",code)
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		await ticks(6)
		verify_view("shift course "+str(code))
	await change_course(KEY_R,0)
	await snap("quarter_street")
	await change_course(KEY_H,0)
	var seen=g.wave.count_in_view(g.camera)
	check("wave in frame",seen>=600,seen)
	await snap("quarter_wave")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
