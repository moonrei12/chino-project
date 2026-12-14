extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(104)
	check("lighting",g.env.ssil_enabled and g.env.volumetric_fog_enabled and g.street_daylight.probes.size()==4)
	await snap(tag+"_play")
	g.tank.hide()
	g.cover.enabled=false
	g.set_process(false)
	g.set_physics_process(false)
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var row
	var corner
	for n in g.get_children():
		if n.get_script()!=preload("res://scripts/row_frontage.gd") or n.hall:continue
		if n.bevel>0.31:corner=n
		if n.blaze and n.global_position.x>0:row=n
	var apex=g.get_node("Apex")
	for item in [["row",row],["bend",corner],["apex",apex]]:
		var n=item[1]
		var mesh
		for m in n.find_children("*","MeshInstance3D",true,false):
			if (m.name.ends_with("_Trim") and m.name.begins_with("Row")) or m.name=="Stacks_Pot":
				mesh=m
				break
		check(item[0]+" found",mesh!=null)
		if not mesh:continue
		var a=mesh.mesh.surface_get_arrays(0)
		var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var centre=Vector3.ZERO
		if n==apex:
			var peak=vs[0]
			for v in vs:
				if v.y>peak.y:peak=v
			var ring=[]
			for v in vs:
				if v.distance_to(peak)<.3 and v.y>peak.y-.008:ring.append(v)
			for v in ring:centre+=v
			centre/=ring.size()
			centre.y-=.22
		else:
			var idx=int(String(mesh.name).substr(3,1))
			centre=Vector3(4.51,10.6+2.15*(idx%3)+1.82,-3.42)
			var normal_dirs={}
			var radii={}
			for j in vs.size():
				var d=vs[j]-centre
				if abs(d.y)>.33 or Vector2(d.x,d.z).length()>.163:continue
				if abs(ns[j].y)<.18 and ns[j].x*d.x+ns[j].z*d.z>.10:
					var key=roundi(atan2(d.z,d.x)*12./PI)
					radii[key]=1
					normal_dirs[roundi(atan2(ns[j].z,ns[j].x)*100.)]=1
			print("POT ",mesh.name," sides=",radii.size()," normal dirs=",normal_dirs.size()," triangles=",a[Mesh.ARRAY_INDEX].size()/3)
			if not tag.ends_with("before"):check("round normals",radii.size()>=20 and normal_dirs.size()>=20)
		g.tank.global_position=n.to_global(Vector3(0,0,7.))
		if n!=apex:
			centre.x-=n.bevel*.42*(5.185+signf(n.bevel)*centre.x)/10.37/mesh.scale.x
		var c=mesh.to_global(centre)
		g.camera.global_position=c+n.global_basis*Vector3(-.95,2.21,1.76)
		g.camera.look_at(c)
		g.camera.fov=24.
		for i in 85:g.cover.step(g,1./60.)
		print("COVER ",g.cover.active," ",n.global_position," ",c)
		await ticks(8)
		await snap(tag+"_"+item[0])
		g.camera.global_position=c+n.global_basis*Vector3(-2.04,1.5,2.19)
		g.camera.look_at(c)
		for i in 85:g.cover.step(g,1./60.)
		await ticks(5)
		await snap(tag+"_"+item[0]+"_side")
		if n==row:
			for v in [["street",Vector3(6.,15.8,13.),Vector3(0.,5.67,0.),39.],["detail",Vector3(3.7,9.,6.54),Vector3(.8,6.8,0.),35.],["lit",Vector3(-4.9,8.,8.),Vector3(0,7.19,0.),36.]]:
				g.camera.fov=v[3]
				g.camera.global_position=n.to_global(v[1])
				g.camera.look_at(n.to_global(v[2]))
				for i in 85:g.cover.step(g,1./60.)
				await ticks(10)
				await snap(tag+"_"+v[0])
				if v[0]=="street":
					RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
					begin(tag+"_street")
					await ticks(154)
					finish()
	g._set_night(true)
	g.camera.fov=39.
	g.camera.global_position=row.to_global(Vector3(6.,15.8,13.))
	g.camera.look_at(row.to_global(Vector3(0.,5.67,0.)))
	await ticks(72)
	check("night sky",g.env.sky.sky_material is ProceduralSkyMaterial and not g.street_daylight.street_haze.visible)
	await snap(tag+"_night")
	g._set_night(false)
	await ticks(72)
	check("lights",row.room_lights.size()>0,row.room_lights.size())
	check("day sky",g.env.sky.sky_material is PhysicalSkyMaterial and g.street_daylight.street_haze.visible)
	await snap(tag+"_day")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
