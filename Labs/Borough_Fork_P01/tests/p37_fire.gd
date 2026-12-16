extends "res://tests/p14_clock.gd"

func ignite(p):
	var e={"vehicle":p,"point":p.node.to_global(Vector3(.65,.91,-1.)), "dir":-p.node.basis.x}
	g.blast.apply(g,e)
	if not p.destroyed:g.blast.apply(g,e)
	check("ignition",p.destroyed and p.flare!=null and p.flare.get_child_count()==3,p.kind)
	return p.flare

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(100)
	var car
	var bus
	for p in g.crowd.parked:
		if p.profile.wren:car=p
		if p.kind=="bus":bus=p
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	var hz=Engine.physics_ticks_per_second
	var light=ignite(car)
	var soot=car.node.get_node("Wren_Body").get_instance_shader_parameter("ash_sites")
	var start=Engine.get_physics_frames()
	await ticks(2*hz)
	var other=ignite(bus)
	await ticks(3*hz)
	if not headless:await snap(tag+"_burn")
	if not headless:begin(tag+"_drive")
	while Engine.get_physics_frames()-start<10*hz-1:await physics_frame
	check("just before",is_instance_valid(light) and car.flare==light and light.light_energy<.01,car.heat)
	await ticks(1)
	check("at ten",car.flare==null and car.heat==10. and bus.flare!=null,[car.heat,bus.heat])
	await ticks(2)
	check("removed",not is_instance_valid(light) and car.destroyed and car.hp==0. and car.node.get_node("Wren_Body").get_instance_shader_parameter("ash_sites")==soot)
	if not headless:finish()
	if not headless:await snap(tag+"_out")
	while Engine.get_physics_frames()-start<12*hz:await physics_frame
	check("second ten",bus.flare==null and bus.heat==10.,bus.heat)
	await ticks(30)
	check("second removed",not is_instance_valid(other))
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
