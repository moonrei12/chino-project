extends "res://tests/damage_check.gd"
func bottom(b):
	var result=INF
	for x in b.body.feet:
		result=minf(result,(b.body.transform*x).y)
	return result

func run():
	set_meta("recorded_keys",{})
	await boot(0)
	check("seven concrete dividers",g.concrete.blocks.size()==9,g.concrete.blocks.size())
	var road=g.concrete.blocks.filter(func(b):return b.small and b.node.position.x>2. and b.node.position.x<5.)[0]
	check("dynamic",road.body is RigidBody3D and road.body.mass==2900. and road.street.mat=="RoadConcrete")
	var base=road.body.position
	place(Vector3(base.x,0,base.z+5.),0.,3.)
	g._update_camera(1.)
	key(KEY_W)
	var min_y=10.
	var tilt=0.
	var loss=0.
	var best=0.
	var residual=0.
	for i in 180:
		await ticks(1)
		if i==40:
			key(KEY_W,false)
			key(KEY_SPACE)
		min_y=minf(min_y,bottom(road))
		tilt=maxf(tilt,rad_to_deg(road.body.basis.y.angle_to(Vector3.UP)))
		loss=maxf(loss,g.concrete.loss)
		best=maxf(best,road.vel.length())
		if i==50: await snap("street_press")
	key(KEY_SPACE,false)
	print("STREET ",[base,road.body.position,tilt,min_y,loss,best,road.vel.length()])
	check("street response",loss>.06 and road.body.position.distance_to(base)>.35 and tilt<45. and min_y>-.001 and road.vel.length()<.03)
	await boot(4)
	var b=g.concrete.blocks[0]
	var pos=b.body.position
	await ticks(36)
	check("static hold",b.body.position.distance_to(pos)<.012)
	for magnitude in [2400.,12200.]:
		if magnitude>3000.:
			await boot(4)
			b=g.concrete.blocks[0]
		# Off-centre stress fixture, independent of the player controller.
		b.body.apply_impulse(Vector3.FORWARD*magnitude,Vector3.UP*.46)
		var peak=0.
		var contact=0.
		var first=0
		var min_bottom=INF
		for i in 220:
			await ticks(1)
			var a=rad_to_deg(b.body.basis.y.angle_to(Vector3.UP))
			if not first and a>65.: first=i
			peak=maxf(peak,a)
			min_bottom=minf(min_bottom,bottom(b))
			contact=a
		print("TIP ",[magnitude,peak,contact,min_bottom,first,b.body.position])
		check("stability "+str(magnitude),min_bottom>-.001 and (contact<1. if magnitude<3000. else peak>65.))
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
