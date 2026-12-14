extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	var buildings=[]
	for n in g.get_children():
		if n.has_meta("footprint") or n.has_meta("screen_wall"): buildings.append(n)
	for wall in g.walls:
		buildings.append_array([wall.visual,wall.rubble])
	var excluded=0
	for prop in g.props:
		if not g.cover.groups.any(func(group):return group.root==prop.node or group.root.is_ancestor_of(prop.node)):
			excluded+=1
	check("building groups only",g.cover.groups.size()==buildings.size() and g.cover.groups.all(func(group):return group.root in buildings),g.cover.groups.size())
	check("all props excluded",excluded==g.props.size() and excluded>0,[excluded,g.props.size()])
	place(Vector3(9.98,0.,16.))
	g._update_camera(1.)
	g.cover.enabled=false
	await ticks(20)
	await snap("street_before")
	g.cover.enabled=true
	await ticks(16)
	var hit=g.flights.ray(Vector3(10.,2.,16.),Vector3(15.,2.,16.))
	check("cover and collision",g.cover.active>0 and not hit.is_empty(),[g.cover.active,g.cover.variants.size()])
	await snap("street_after")
	place(Vector3(-12.,0.,-3.7))
	g._update_camera(1.)
	await ticks(14)
	await snap("street_station")
	place(Vector3(0.,0.,40.))
	g._update_camera(1.)
	await ticks(20)
	check("restored",g.cover.active==0,g.cover.active)
	set_meta("lab_course",8)
	await boot(false)
	place(Vector3(0.,0.,26.))
	g._update_camera(1.)
	await ticks(10)
	var bus=g.crowd.parked.filter(func(p):return p.kind=="bus")[0]
	var tip=g.tip_node.to_global(g.tip_offset)
	var edge=bus.origin.z+bus.length
	var gap=tip.z-edge
	print("ORIGINAL gap ",gap," tip ",tip," bus ",edge)
	# Same bus fixture as the original X. First verify direct overlap still blocks.
	var old=g.tank.position
	place(old-Vector3.BACK*(gap+.035))
	g._update_camera(1.)
	await ticks(3)
	var contact=g._predict()
	fire_click()
	await ticks(2)
	check("bus contact",contact.blocked and g.guide.reason.contains("BUS") and g.shots.is_empty() and g.detonations==0 and g.cooldown==0.,[g.guide.reason,contact.point])
	await snap("gap_contact")
	place(old)
	g._update_camera(1.)
	await ticks(3)
	var result=g._predict()
	check("bus gap",gap>0. and not result.blocked and result.get("vehicle")==bus and not g.guide.blocked,[gap,result.point])
	await snap("gap_open")
	fire_click()
	await ticks(2)
	check("bus hit",g.detonations==1 and g.last_impact.point.distance_to(result.point)<.01 and g.shots.is_empty() and g.cooldown>0.,[g.last_impact,g.detonations])
	await ticks(4)
	await snap("gap_effect")
	var original={}
	for mesh in bus.node.find_children("*","GeometryInstance3D",true,false):
		original[mesh]=mesh.material_override
	place(Vector3(-2.96,0.,15.))
	g._update_camera(1.)
	await ticks(16)
	check("bus materials intact",not original.is_empty() and original.keys().all(func(mesh):return mesh.material_override==original[mesh] and mesh.transparency==0.),original.size())
	await snap("street_bus")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)