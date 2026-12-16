extends "res://tests/p22_drive.gd"

func run():
	if "contact_review" not in OS.get_cmdline_user_args():
		await super.run()
		return
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var s=g.surface_hits
	await ticks(120)
	var f=g.facades.faces[0]
	var at=f.bays[0].at+Vector3.UP*g.tip_node.to_global(g.tip_offset).y
	var p=g.camera.unproject_position(at)
	var e=InputEventMouseButton.new()
	e.device=61
	e.button_index=MOUSE_BUTTON_RIGHT
	e.position=p
	e.pressed=true
	g.pointer_uv=p/root.get_visible_rect().size
	g.mouse_active=true
	await ticks(160)
	begin(tag+"_idle")
	await ticks(210)
	finish()
	begin(tag+"_aux")
	g._unhandled_input(e)
	await ticks(300)
	e.pressed=false
	g._input(e)
	finish()
	check("right_button",s.count[2]>20,s.count)
	await snap(tag+"_aux")
	# Same camera. Artificial overload of three additional surface events
	# each physics tick, including exact mesh lookups and material effects.
	var car=g.crowd.parked[1]
	var n=car.node
	var paint=n.to_global(Vector3(2.,.68,.36))
	var ground={"point":g.tank.position+Vector3(3.,0.,-3.),"type":"street","normal":Vector3.UP}
	var max_chips=0
	await ticks(25)
	begin(tag+"_stress")
	for i in 300:
		var h=s.vehicle_hit(car,paint,paint-n.global_basis.x*2.)
		if h:s.apply(h,i%3)
		var face=g.facades.faces[1 if i%2 else 2]
		var pos=face.bays[(i/2)%5].at+face.t*(.91*sin(i*.51))+Vector3.UP*(1.45+.33*sin(i*.31))
		var wall=s.pick(pos-face.n,face.n,2.5,true)
		if wall:s.apply(wall,2)
		ground.point=g.tank.position+Vector3(3.*sin(float(i)),0.,3.*cos(float(i)))
		s.apply(ground,1)
		max_chips=maxi(max_chips,s.bits.size())
		await physics_frame
	finish()
	check("stress",max_chips<=96 and s.stamps.size()==24,[s.count,max_chips,s.stamps.size()])
	await ticks(50)
	check("sleep",not s.is_processing())
	await snap(tag+"_stress")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
