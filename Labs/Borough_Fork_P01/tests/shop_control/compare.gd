extends "res://tests/run.gd"
func run():
	var args=OS.get_cmdline_user_args()
	var tag="street_"+args[1]
	var model=load("res://tests/shop_control/Prior.glb")
	var finish_shader=load("res://tests/shop_control/prior.gdshader")
	model.take_over_path("res://assets/borough/Borough_Apex.glb")
	finish_shader.take_over_path("res://scripts/borough_apex.gdshader")
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	print("CONTROL ",a.MODEL==model," ",a.FINISH==finish_shader," ",a.materials.keys())
	var id=a.facade_ids[1]
	var f=g.facades.faces[id]
	var centre=f.bays[4].at-f.n*6.6
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),centre)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	if "load" in args:check("swarm",preload("res://scripts/fork_swarm.gd").spawn(g,600))
	print("VIEW ",g.view_panel.values,root.size," GPU ",RenderingServer.get_video_adapter_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var road=g.roadbed
	var r=g.scene_fx.residue
	road.pattern_rng.seed=1934
	r.stone_rng.seed=305
	await ticks(60)
	var times=[]
	var holes=[]
	begin(tag+"_rush")
	for j in 270:
		if j%42==12:
			var i=int(j/42)
			var coord=[Vector2(-6.,.4),Vector2(5.2,.4),Vector2(-4.9,-4.1),Vector2(3.6,-4.7),Vector2(-.4,-5.6),Vector2(8.9,-2.),Vector2(5.3,.47)][i]
			var p=centre+f.t*coord.x+f.n*coord.y
			if road.dent(p):
				r.scatter(road,p)
				times.append(road.last_ms)
				holes.append(p)
			if i==2 or i==4:
				for k in [i,i+1]:g.facades.open(id,k,2.59)
		await physics_frame
	finish()
	await ticks(145)
	print("COST ",times," tiles ",road.cells.size()," stored ",r.stored," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	check("edited",holes.size()>=6 and a.debris.piles.size()==4)
	var err=0.
	for centre_hole in holes:
		for z in range(-12,13):
			for x in range(-12,13):
				var p=centre_hole+Vector3(x*.125+.043,0,z*.125+.027)
				var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP,4096))
				err=maxf(err,absf(road.height_at(p)-hit.position.y) if hit else 5.)
	check("heights",err<.003,err)
	await snap(tag+"_play")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for node in g.get_children():
		if node is CanvasLayer:node.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for shot in [["road",holes[0],Vector3(.55,4.5,4.)],["wall",f.bays[3].at+Vector3.UP*2.9,-f.n*10.5+Vector3.UP*3.1+f.t*2.6],["roof",f.bays[4].at+Vector3.UP*8.,-f.n*9.8+Vector3.UP*4.5+f.t*4.8]]:
		g.camera.position=shot[1]+shot[2]
		g.camera.look_at(shot[1])
		await ticks(7)
		await snap(tag+"_"+shot[0])
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(310)
	print("DONE failures=",failures)
	quit(failures)
