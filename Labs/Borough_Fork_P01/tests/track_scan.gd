extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(0)
	var b=g.track_rigs[0].belt
	print("belt ",b.get_aabb(),b.transform)
	for w in g.wheels.slice(0,10): print(w[0].name,w[2])
	var profile={}
	for i in b.mesh.get_surface_count():
		for pt in b.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var z=roundi(pt.z*10)
			if absi(z)>=17: profile[z]=minf(profile.get(z,99.),pt.y)
	profile.sort()
	print(profile)
	for p in g.props:
		if not p.lane and abs(p.node.position.x)<8 and p.node.position.z>0.: print("road ",p.kind,p.node.position)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	quit()
