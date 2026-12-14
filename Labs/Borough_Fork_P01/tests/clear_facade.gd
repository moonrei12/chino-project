extends "res://tests/flight_check.gd"

func view(at:Vector3,body_yaw:float,az:float,pitch:float=47.):
	place(at,deg_to_rad(body_yaw))
	g.view_panel.apply([16.,31.,pitch,az,0.,0.])
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	for i in 24:g.cover.step(g,1./60.)

func state():
	var out=[]
	for section in g.cover.groups:
		if section.mix>0.:
			out.append([section.root.name,section.root.position,section.mix])
	return out

func shot(tag):
	await ticks(10)
	await snap(("old_" if "before" in OS.get_cmdline_user_args() else "new_")+tag)

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	g.set_physics_process(false)
	g.hud.get_parent().visible=false
	var id=g.facades.faces.find_custom(func(f):return f.at.is_equal_approx(Vector3(-12.,0.,79.)) and f.n==Vector3.LEFT)
	check("storefront",id>=0,id)
	var face=g.facades.faces[id]
	for j in face.bays.size():
		if absf(face.bays[j].at.z-72.)<2.1:g.facades.open(id,j,3.)
	await ticks(88)
	var wall=Vector3(-12.,0.,72.)
	view(wall+Vector3.RIGHT*.82,0.,49.)
	check("side visible",state().is_empty(),state())
	await shot("street_edge")
	view(wall+Vector3.RIGHT*.6,-42.,48.)
	check("oblique visible",state().is_empty(),state())
	await shot("street_angle")
	view(wall+Vector3.RIGHT*.82,0.,-77.)
	check("foreground",g.cover.active>0,state())
	await shot("roof_in_front")
	view(wall+Vector3.RIGHT*.82,0.,49.)
	check("restores",state().is_empty(),state())
	for i in range(4,7):g._damage_wall(i,2,Vector3(10,1,-31+2*i))
	await ticks(80)
	view(Vector3(9.25,0,-21),0.,-75.)
	check("visible at broken wall",state().is_empty(),state())
	await shot("brick_edge")
	view(Vector3(8.1,0,-21),0.,73.)
	check("opposite roof",g.cover.active>0,state())
	view(Vector3(12.8,0,4.),180.,38.5)
	check("partial roof",g.cover.active>0,state())
	await shot("ordinary_roof")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
