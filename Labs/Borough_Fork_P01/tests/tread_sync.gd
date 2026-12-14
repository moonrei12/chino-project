extends "res://tests/flight_check.gd"

func motion(label:String,frames:int):
	var m=g.motors
	var initial=m.events
	var prev=g.belt_uv
	var counted=Vector2i.ZERO
	var displacement=Vector2.ZERO
	var drift=0.
	for j in frames:
		await physics_frame
		displacement+=g.belt_motion
		for track in g.tracks:
			var k=0 if track[1]>0 else 1
			var uv=track[0].uv1_offset.y
			var d=wrapf(uv-prev[k],-.5,.5)
			drift=maxf(drift,absf(d*3.2-g.belt_motion[k]))
			counted[k]+=absi(floori((prev[k]+d)*16.)-floori(prev[k]*16.))
			prev[k]=uv
	check(label,counted==m.events-initial and drift<.00001,[counted,m.events-initial,displacement,drift])
	return displacement

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	place(Vector3(0,0,92))
	await ticks(16)
	key(KEY_W)
	var straight=await motion("straight",186)
	check("forward",straight.x>5. and is_equal_approx(straight.x,straight.y))
	key(KEY_A)
	var curve=await motion("curve",60)
	check("split",absf(curve.x-curve.y)>.25)
	key(KEY_A,false)
	key(KEY_W,false)
	key(KEY_SPACE)
	await motion("brake",143)
	key(KEY_SPACE,false)
	var rest=g.motors.events
	await motion("stationary",62)
	check("rest",rest==g.motors.events and g.motors.links[0].volume_linear<.001 and g.motors.rub[1].volume_linear<.001)
	key(KEY_D)
	var spin=await motion("pivot",90)
	check("opposite",spin.x*spin.y<0.)
	key(KEY_D,false)
	await ticks(50)
	key(KEY_S)
	var reverse=await motion("reverse",145)
	check("backwards",reverse.x<0. and reverse.y<0.)
	key(KEY_S,false)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
