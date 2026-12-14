extends "res://tests/damage_check.gd"
func simulate(tag,tm,bm,mu,x=0.,hold=false,reverse=false):
	await boot(4)
	var b=g.concrete.blocks[0]
	g.inertia=g.Motion.new(tm)
	b.body.mass=bm
	g.common.divider_friction=mu
	g.common.divider_static=minf(1.,mu+.14)
	var pos=b.body.position
	place(Vector3(x,0.,29.),0.,-4. if reverse else 4.)
	if reverse: place(Vector3(x,0.,19.),0.,-4.)
	var trace=FileAccess.open(out+tag+"_forces.csv",FileAccess.WRITE)
	trace.store_line("tick,vehicle,actual,divider,distance,lean,yaw,loss,impulse,vehicle_z,divider_z")
	var min_y=10.
	var max_lean=0.
	var peak_spin=0.
	var first_drop=0.
	var peak_v=0.
	var next_v=0.
	var peak_yaw=0.
	var stall=0.
	var last=0.
	var peak_d=0.
	var prior=4.
	var slow=0.
	var code=KEY_S if reverse else KEY_W
	key(code)
	for i in (370 if hold else 185):
		if i==32 and not hold:
			key(code,false)
			key(KEY_SPACE)
		await ticks(1)
		var v=absf(g.measured)
		if g.concrete.loss>first_drop:
			first_drop=g.concrete.loss
			next_v=v
		var lean=rad_to_deg(b.node.basis.y.angle_to(Vector3.UP))
		max_lean=maxf(max_lean,lean)
		peak_v=maxf(peak_v,b.vel.length())
		peak_spin=maxf(peak_spin,absf(b.spin))
		peak_yaw=maxf(peak_yaw,absf(rad_to_deg(b.node.rotation.y)))
		var dist=b.body.position.distance_to(pos)
		peak_d=maxf(peak_d,dist)
		for point in b.body.get_child(0).shape.points:
			min_y=minf(min_y,(b.body.transform*point).y)
		if i>300: stall=maxf(stall,v)
		if i>24 and i<32: slow+=v/7.
		trace.store_csv_line(PackedStringArray([i,g.speed,v,b.vel.length(),dist,lean,rad_to_deg(b.node.rotation.y),g.concrete.loss,g.concrete.total_reaction,g.tank.position.z,b.body.position.z]))
		prior=v
		last=v
	trace.close()
	key(code,false)
	key(KEY_SPACE,false)
	print("LOAD ",tag," Dv=",snappedf(first_drop,.001)," after=",snappedf(next_v,.001)," rolling=",snappedf(slow,.001)," slide=",snappedf(peak_d,.001)," peak=",snappedf(peak_v,.01)," tilt=",snappedf(max_lean,.01)," yaw=",snappedf(peak_yaw,.01)," floor=",snappedf(min_y,.0001)," stall=",snappedf(stall,.001)," z=",snappedf(g.tank.position.z,.01)," end=",b.broken)
	if hold:
		var pinned=g.tank.position.z
		key(KEY_S)
		await ticks(85)
		key(KEY_S,false)
		check("release",g.concrete.jam==null and g.tank.position.z>pinned+.48,g.tank.position.z-pinned)
	return [first_drop,slow,peak_d,max_lean,peak_yaw,stall,b.broken,min_y]

func run():
	set_meta("recorded_keys",{})
	var normal=await simulate("standard",50000.,4000.,.70)
	var light=await simulate("light",50000.,1500.,.70)
	var heavy=await simulate("heavy",50000.,5000.,.70)
	var smaller=await simulate("lighter_player",30000.,4000.,.70)
	var slick=await simulate("slick",50000.,4000.,.25)
	var edge=await simulate("corner",50000.,4000.,.70,2.48)
	var stop=await simulate("pinned",50000.,4000.,.70,0.,true)
	var back=await simulate("reverse",50000.,4000.,.70,0.,false,true)
	check("mass trend",light[0]<normal[0] and normal[0]<heavy[0] and smaller[0]>normal[0])
	check("sliding friction",slick[2]>normal[2] and slick[1]>normal[1])
	check("eccentric",edge[4]>normal[4]+4.)
	check("bounded",not stop[6] and stop[5]<.001 and stop[7]>-.001 and g.measured<.01)
	check("back",back[0]>.05 and back[2]>.5)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
