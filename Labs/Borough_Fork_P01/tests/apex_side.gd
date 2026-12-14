extends "res://tests/run.gd"

func probe(surface,i,height):
	var p=surface.bays[i].at+Vector3.UP*height
	var ray=PhysicsRayQueryParameters3D.create(p-surface.n*2.,p+surface.n*5.,g.HARD|g.WALL)
	var hit=g.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit:return -100.
	return (hit.position-p).dot(surface.n)
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(24)
	var a=g.get_node("Apex")
	var f=g.facades.faces[a.facade_ids[0]]
	var right=g.facades.faces[a.facade_ids[2]]
	var left=g.facades.faces[a.facade_ids[1]]
	g.tank.visible=false
	g.set_process(false)
	g.set_physics_process(false)
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n in g.get_children():
		if n is CanvasLayer:n.visible=false
	g.camera.fov=45.
	g.camera.global_position=a.to_global(Vector3(.46,2.13,5.8))
	g.camera.look_at(a.to_global(Vector3(0,1.96,2.08)))
	for i in range(3):
		if i>0:g.facades.impact(f.bays[0].body,f.n*(.52 if i==1 else .99),-f.n)
		check("glass_"+str(i),a.glass_state==i and a.glass[i].size()>0 and a.glass[i][0].visible and a.mask==0)
		await ticks(4)
		await snap("shopstate"+str(i))
	var point=right.bays[3].at
	g.camera.global_position=point-right.n*9.+right.t*2.+Vector3.UP*4.3
	g.camera.look_at(point+Vector3.UP*2.3)
	await ticks(6)
	check("intact",absf(probe(right,3,1.3))<.02)
	await snap("side_before")
	for depth in [.72,1.7,3.]:
		g.facades.open(a.facade_ids[2],3,depth)
		await ticks(11)
		var d=probe(right,3,1.3)
		check("depth",absf(d-depth)<.025,d)
		check("local_only",a.mask==(1<<12) and absf(probe(right,4,1.3))<.025 and absf(probe(right,3,6.5))<.025 and absf(probe(left,3,1.3))<.025)
	await ticks(100)
	await snap("side_after")
	g.facades.open(a.facade_ids[2],3,1.)
	check("no_heal",absf(probe(right,3,1.3)-3.)<.025)
	g.camera.global_position=a.to_global(Vector3(.6,13.,-9.))
	g.camera.look_at(g.tank.global_position+Vector3.UP)
	for i in 24:g.cover.step(g,.0167)
	var cut=0.
	for chunk in g.cover.groups:
		if chunk.root==a:cut=chunk.mix
	check("covered",cut>.95,cut)
	g.camera.global_position=g.tank.global_position+g.view_panel.offset
	g.camera.look_at(g.tank.global_position+Vector3.UP*.8)
	for i in 35:g.cover.step(g,.0167)
	for chunk in g.cover.groups:
		if chunk.root==a:check("restored",chunk.mix<.01 and a.mask==(1<<12) and a.materials.Stock.get_shader_parameter("breached")==a.mask)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(280)
	print("DONE failures=",failures)
	quit(failures)
