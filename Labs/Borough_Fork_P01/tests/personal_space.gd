extends "res://tests/flight_check.gd"
func sample(label):
	var coords=PackedVector3Array()
	var bins={}
	var pairs=0
	var close=0
	var worst=10.
	var near=0
	for i in g.crowd.COUNT:
		if g.crowd.alive[i]:coords.append(g.crowd.pos[i])
	if g.wave:
		for i in g.wave.capacity:
			if g.wave.down[i]==0.:coords.append(g.wave.pos[i])
	for p in coords:
		var cell=Vector2i(floori(p.x),floori(p.z))
		if p.distance_squared_to(g.tank.position)<64.:near+=1
		for dx in [-1,0,1]:
			for dz in [-1,0,1]:
				var bucket=bins.get(cell+Vector2i(dx,dz))
				if not bucket:continue
				for other in bucket:
					var d=p.distance_to(other)
					worst=minf(worst,d)
					if d<.5:
						if pairs<3:print("NEAR ",p," ",other)
						pairs+=1
					if d<.62:close+=1
		bins.get_or_add(cell,[]).append(p)
	print("GAP ",label," n ",coords.size()," within8 ",near," min ",snappedf(worst,.001)," pairs50 ",pairs," pairs62 ",close," visible ",g.wave.count_in_view(g.camera) if g.wave else 0)
	if "baseline" not in OS.get_cmdline_user_args():
		check("space "+label,pairs==0,pairs)
		if g.road600 and not g.packed_trial and label=="idle":check("600 in frame",g.wave.count_in_view(g.camera)==600)

func run():
	set_meta("recorded_keys",{})
	var args=OS.get_cmdline_user_args()
	out+="spacing/"
	DirAccess.make_dir_recursive_absolute(out)
	for mode in ["dense","road","lite","normal","horde"]:
		if not headless and mode not in ["dense","road"]:continue
		if "short" in args and mode!="horde":continue
		set_meta("packed_trial",mode in ["dense","lite"])
		set_meta("swarm_lite",mode=="lite")
		set_meta("road600",mode=="road")
		await boot(mode!="normal")
		print("MODE ",mode)
		sample("start")
		if not headless:await snap(mode+"_start")
		await ticks(260)
		sample("idle")
		if not headless:await snap(mode+"_rest")
		await ticks(95)
		sample("waiting")
		key(KEY_W)
		await ticks(145)
		sample("driving")
		key(KEY_W,false)
		key(KEY_SPACE)
		await ticks(165)
		sample("braking")
		key(KEY_SPACE,false)
		if not headless:await snap(mode+"_brake")
		current_scene.queue_free()
		await process_frame
		await process_frame
	OS.delay_msec(310)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
