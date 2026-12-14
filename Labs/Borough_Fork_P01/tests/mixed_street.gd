extends "res://tests/flight_check.gd"
# Simultaneous scripted effects, not a timing replay of player controls.
func event(pos:Vector3,dir:Vector3,item=null):
	g._detonate({"id":-1,"point":pos,"dir":dir,"vehicle":item,"wall":{}})

func run():
	set_meta("recorded_keys",{})
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(true)
	g.view_panel.apply([30.,46.,50.,16.,0.,6.])
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(45)
	var start=g.wave.count_in_view(g.camera)
	var cars=[]
	for car in g.crowd.parked:
		if g.camera.is_position_in_frustum(car.origin+Vector3.UP):cars.append(car)
	check("visible cars",cars.size()>=2,[start,cars.size()])
	var maxima=[0,0,0,0,0,0,0]
	var rb=g.concrete.pieces.pool
	var face=g.facades.faces.filter(func(f):return not f.prototype and f.at.x==12. and f.at.z==23.)[0]
	var bay=face.bays[1]
	# Put a shopfront and active street into the same viewport.
	print("BAY ",bay.at," ",g.camera.is_position_in_frustum(bay.at))
	await ticks(15)
	begin("sw_city_rush")
	for i in 330:
		if i==12:
			event(bay.at+Vector3.UP*1.4-Vector3.RIGHT*.14,Vector3.RIGHT)
		if i==24:event(Vector3(0.,1.,1.),Vector3.FORWARD)
		if i in [36,44,52,60,68]:
			var idx=int((i-36)/8.)
			if idx<cars.size():
				var car=cars[idx]
				event(car.origin+Vector3.UP,Vector3.RIGHT,car)
		if i==96:event(bay.at+Vector3.UP*1.4,Vector3.RIGHT)
		if i==155:event(Vector3(5.,1.,4.),Vector3.FORWARD)
		await physics_frame
		if i%4!=0:continue
		var stats=[g.flights.flying.size(),g.fragments.size(),g.active_props.size(),g.bits.active.size(),g.coaches.filter(func(c):return c.velocity>.001).size(),rb.filter(func(b):return b.visible and not b.sleeping).size(),g.scene_fx.pool.filter(func(f):return f.node.visible).size()]
		for k in stats.size():maxima[k]=maxi(maxima[k],stats[k])
	finish()
	print("PEAKS falling fragments props loose cars rubble effects ",maxima)
	check("motion",maxima[0]>10 and maxima[4]>0 and maxima[5]>0 and maxima[6]>1)
	check("caps",maxima[1]<=72 and maxima[5]<=g.common.rubble_limit and maxima[6]<=12)
	await ticks(130)
	for t in [0,300,540,900]:
		await ticks(t)
		var stats=[g.fragments.size(),g.active_props.size(),g.matter.sliding.size(),g.flights.flying.size(),g.scene_fx.pool.filter(func(f):return f.node.visible).size(),g.bits.active.size(),g.matter.fires.size()]
		print("LIVE +",t," fragments props shifts falling effects loose fires ",stats)
		if stats.slice(0,6)==[0,0,0,0,0,0] and g.matter.fires.is_empty():break
	check("retire",g.bits.active.is_empty() and g.fragments.is_empty() and g.active_props.is_empty() and g.matter.sliding.is_empty() and g.flights.flying.is_empty() and not g.scene_fx.pool.any(func(f):return f.node.visible))
	if not headless:await snap("sw_city_end")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(330)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
