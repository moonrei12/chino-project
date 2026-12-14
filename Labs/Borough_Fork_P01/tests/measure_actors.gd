extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(true)
	var gun=g.tip_node
	var mesh=gun.mesh
	var verts=PackedVector3Array()
	for i in mesh.get_surface_count():verts.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	print("gun ",gun.global_transform," aabb ",mesh.get_aabb()," pivot ",g.turret.global_position," tank ",g.tank.position)
	for region in [[0.,.2],[.2,.6],[.6,1.],[1.,2.],[2.,3.],[3.,6.]]:
		var lo=INF
		var hi=-INF
		for v in verts:
			var d=v.z-g.tip_offset.z
			if d>=region[0] and d<region[1]:
				var y=gun.to_global(v).y-g.tank.position.y
				lo=minf(lo,y)
				hi=maxf(hi,y)
		print("segment ",region," ",lo," ",hi)
	var walk=g.crowd.people.mesh
	var tex=walk.surface_get_material(0).get_shader_parameter("poses")
	print("people ",walk.get_aabb()," tex ",tex)
	if tex:
		var img=tex.get_image()
		var lo=INF
		var hi=-INF
		var hh=[]
		for j in 24:
			var h=0.
			for k in walk.surface_get_array_len(0):h=maxf(h,img.get_pixel(k,2*j).g)
			hh.append(h)
			lo=minf(lo,h)
			hi=maxf(hi,h)
		print("poses ",hh," minmax ",lo," ",hi," visible ",(lo-.12*.499)*1.005," ",(hi-.12*.31)*1.005)
	for gr in g.cover.groups:
		if gr.root.has_meta("footprint"):print("building ",gr.root.position," ",gr.box)
	for p in g.props:
		if p.kind in ["barrier","barricade","fence"] and not p.has("heavy_id"):print("prop ",p.get("catalog")," ",p.node.position," ",p.width," ",p.length," ",p.node.get_meta("size",Vector3.ZERO))
	current_scene.queue_free()
	await process_frame
	quit()
