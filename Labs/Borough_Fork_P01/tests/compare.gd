extends SceneTree
var keys={}
var g
var failed=0

func _initialize():
	call_deferred("run")

func check(label,ok,v):
	print(label," ",ok," ",v)
	if not ok: failed+=1

func reset(active):
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	if not active: g.crowd.toggle()
	for i in 120: await physics_frame

func run():
	set_meta("recorded_keys",keys)
	set_meta("breakthrough",true)
	var sample=[]
	for active in [false,true]:
		await reset(active)
		var error=0.0
		var angle_error=0.0
		keys[KEY_W]=true
		for i in 420:
			await physics_frame
			if active:
				error=maxf(error,g.tank.position.distance_to(sample[i].origin))
				angle_error=maxf(angle_error,absf(g.tank.rotation.y-sample[i].basis.get_euler().y))
			else:
				sample.append(g.tank.transform)
		keys[KEY_W]=false
		if active:
			check("same W path, 420 ticks",error<.001 and angle_error<.0001 and g.wave.remaining<600,[error,angle_error,g.wave.remaining])
		keys[KEY_S]=true
		var stopped=false
		var first_reverse=0
		for i in 180:
			await physics_frame
			if absf(g.speed)<.0001: stopped=true
			if g.speed<0:
				first_reverse=i+1
				break
		keys[KEY_S]=false
		check("reversal crosses rest",stopped and first_reverse>90,[stopped,first_reverse])
		for i in 110: await physics_frame
		check("settled body",g.inertia.spring.length()<.001,g.inertia.spring)
	await reset(true)
	for i in 1200: await physics_frame
	check("22s stationary",g.wave.remaining==660 and g.wave.count_in_view(g.camera)>=600,[g.wave.remaining,g.wave.on_screen])
	var a=0.
	var peak=0.
	var error=0.
	for i in 390:
		var new_angle=g.inertia.pan(a,-PI/2,1./60.)
		peak=maxf(peak,absf(angle_difference(a,new_angle)*60))
		a=new_angle
		error=maxf(error,-PI/2-a)
	check("pan settling",absf(a+PI/2)<.001 and peak<=.411 and error<.001,[a,peak,error])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(240)
	await process_frame
	print("failures=",failed)
	quit(failed)
