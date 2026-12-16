extends "res://tests/p14_clock.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	set_meta("recorded_keys",{})
	await ticks(90)
	print("CAM ",g.view_panel.values)
	var count={}
	for c in g.coaches:
		var k=c.p.node.get_meta("crush_type")
		count[k]=count.get(k,0)+1
	check("no cab",g.coaches.size()==18 and not count.has("cab") and not g.find_child("Vehicle_taxi*",true,false),count)
	var a=g.get_node("Apex")
	var origin=g.tank.transform
	var junction=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	var mat=g.streets.intact.ClosedTrim
	var orig=g.streets.intact.Trim.shader
	var test=mat.shader
	var trim=[]
	for obj in g.find_children("*","MeshInstance3D",true,false):
		if obj.material_override==mat:trim.append(obj)
	var swaps={}
	for id in g.streets.sealed:
		for pair in g.streets.parts[id]:
			if pair[0]=="Trim":swaps[id+"_Trim"]=[pair[1],g.streets.sealed[id]]
	check("variants",swaps.size()==6 and trim.size()>0)
	print("TRIM ",trim.size()," ",swaps.size())
	for spot in ["junction","start"]:
		g.tank.transform=origin if spot=="start" else junction
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(55)
		for mode in ["base","back","back2","base2"]:
			mat.shader=orig if mode.begins_with("base") else test
			for obj in trim:
				if swaps.has(String(obj.name)):obj.mesh=swaps[String(obj.name)][int(not mode.begins_with("base"))]
			for i in 36:await process_frame
			begin(tag+"_"+spot+"_"+mode)
			for i in 95:await process_frame
			finish()
			if not mode.ends_with("2"):await snap(tag+"_"+spot+"_"+mode)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
