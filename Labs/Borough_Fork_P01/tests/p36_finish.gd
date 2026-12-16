extends "res://tests/p14_clock.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(95)
	var car
	for p in g.crowd.parked:
		if p.profile.wren:car=p
	var body=car.node.get_node("Wren_Body")
	var glass=car.node.get_node("Wren_Glass")
	var eye=Camera3D.new()
	g.add_child(eye)
	eye.fov=35.
	eye.current=true
	frame_car(eye,car)
	body.material_override.set_shader_parameter("soil_amount",0.)
	await ticks(12)
	await snap(tag+"_clean")
	body.material_override.set_shader_parameter("soil_amount",1.)
	await ticks(12)
	await snap(tag+"_film")
	var marks=[Vector3(.75,.82,-1.68),Vector3(-.6,1.,1.89)]
	g.blast._soot(car,marks[0],180.)
	await ticks(12)
	await snap(tag+"_soot")
	var first=body.get_instance_shader_parameter("ash_sites")
	check("front only",first.x>0. and first.y==0. and first==glass.get_instance_shader_parameter("ash_sites"),first)
	var event={"point":car.node.to_global(marks[0]),"dir":-car.node.basis.x,"vehicle":car}
	g.blast.apply(g,event)
	await ticks(65)
	frame_car(eye,car)
	await ticks(8)
	await snap(tag+"_impact")
	check("single stamp retained",body.get_instance_shader_parameter("ash_sites")==first)
	g.blast.apply(g,{"point":car.node.to_global(marks[1]),"dir":car.node.basis.x,"vehicle":car})
	await ticks(40)
	var other=body.get_instance_shader_parameter("ash_sites")
	check("second stamp",other.x==first.x and other.y>0. and other.z==0.,other)
	for n in 6:g.blast._soot(car,Vector3(-.9,.65,-1.5+.59*n),160.)
	check("bounded",car.node.get_meta("soot_marks").size()==4)
	await ticks(220)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func frame_car(eye,car):
	eye.position=car.node.to_global(Vector3(5.42,4.2,-4.13))
	eye.look_at(car.node.global_position+Vector3.UP*.75)
	eye.reset_physics_interpolation()
