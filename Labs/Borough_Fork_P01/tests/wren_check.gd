extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(95)
	var car=g.crowd.parked[1]
	var n=car.node
	var s=g.surface_hits
	var gl=n.get_node("Wren_Glass")
	var shell=n.get_node("Wren_Body")
	check("batch",car.profile.parts.size()==2 and gl.get_blend_shape_count()==16 and shell.get_blend_shape_count()==16)
	check("lenses",g.fixture_damage.by_kind.get("vehicle_lens")==12)
	print("POS ",n.global_position," ",g.tank.global_position," ",g.camera.unproject_position(n.global_position)," ",g.view_panel.values)
	await snap(tag+"_start")
	var game=g.camera
	var eye=Camera3D.new()
	g.add_child(eye)
	eye.position=n.to_global(Vector3(4.9,3.12,-5.85))
	eye.look_at(n.to_global(Vector3(0,.79,0)))
	eye.fov=28.
	eye.current=true
	await ticks(14)
	await snap(tag+"_detail")
	eye.position=n.to_global(Vector3(-3.22,2.84,6.94))
	eye.look_at(n.to_global(Vector3(0,.83,.34)))
	await ticks(14)
	await snap(tag+"_rear")
	var pane=s.vehicle_hit(car,n.to_global(Vector3(2.,1.25,.5)),n.to_global(Vector3(.06,1.25,.5)))
	var door=s.vehicle_hit(car,n.to_global(Vector3(2.,.71,.5)),n.to_global(Vector3(.06,.71,.5)))
	check("glass",pane.get("type")=="car_glass",pane.get("type"))
	check("door",door.get("type")=="body",door.get("type"))
	game.current=true
	eye.queue_free()
	await ticks(25)
	var first=-1
	var broken=-1
	var top=0.
	var overlap=0
	var start=g.tank.position
	var speed=0.
	var lowest=999.
	var last=start
	var mark=false
	key(KEY_W)
	for i in 445:
		await ticks(1)
		var moved=g.tank.position.distance_to(last)*60.*3.6
		last=g.tank.position
		speed=maxf(speed,moved)
		if car.profile.peak>0. and first<0:first=i
		if first>=0 and g.tank.position.distance_to(start)<14.:
			lowest=minf(lowest,moved)
			if not g._clear(g.tank,g.hull_col,g.tank.transform):overlap+=1
		if car.profile.windscreen_broken and broken<0:
			broken=i
			await snap(tag+"_glass")
			last=g.tank.position
		top=maxf(top,g.tank_mesh.position.y)
		if not mark and car.profile.peak>.75:
			await snap(tag+"_roll")
			mark=true
			last=g.tank.position
		if g.tank.position.distance_to(start)>15.:break
	key(KEY_W,false)
	print("ROLL ",[first,broken,top,overlap,car.profile.peak,g.crush_count,g.tank.position.distance_to(start),speed,lowest,car.profile.approach,gl.get_instance_shader_parameter("lost_panes"),shell.get_blend_shape_value(0)])
	check("progress",first>=0 and broken>first and car.profile.peak>.9 and g.crush_count>=1 and g.tank.position.distance_to(start)>14.)
	check("clearance",overlap==0)
	check("wear",int(gl.get_instance_shader_parameter("lost_panes"))>0)
	await snap(tag+"_end")
	var inspect=Camera3D.new()
	g.add_child(inspect)
	inspect.position=n.to_global(Vector3(4.9,3.12,-5.85))
	inspect.look_at(n.to_global(Vector3(0,.79,0)))
	inspect.fov=28.
	inspect.current=true
	await ticks(18)
	await snap(tag+"_bent")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)