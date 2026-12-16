extends RefCounted
# Reproducible street load. Keep the saved camera, fill streets from the player out.
static func spawn(g,count:int,combat:=false)->bool:
	var candidates:Array[Vector3]=[]
	var eye:Vector3=g.tank.position
	var rng:=RandomNumberGenerator.new()
	rng.seed=15974
	for row in range(-36,37):
		for col in range(-36,37):
			var p:=eye+Vector3((col+.5*(row&1))*1.095+rng.randf_range(-.055,.055),0.,row*.99+rng.randf_range(-.05,.05))
			if combat and (p.distance_to(eye)<9. or p.distance_to(eye)>15. or (row+2*col)%4!=0):continue
			if g.roadbed.edge(p)<.44 or absf(p.x)>47.5:continue
			if p.dot(g.point(0,1))>40. or p.dot(g.point(0,-1,g.WEST))>41. or p.dot(g.point(0,-1,g.EAST))>41.:continue
			if g.crowd.blocked[g.crowd.index(g.crowd.cell(p))]:continue
			var local:Vector3=g.tank.to_local(p)
			if absf(local.x)<2.5 and absf(local.z)<4.:continue
			var free=true
			for car in g.crowd.parked:
				var q:Vector3=car.node.to_local(p)
				if absf(q.x)<car.width+.5 and absf(q.z)<car.length+.5:
					free=false
					break
			if free:candidates.append(p)
	if candidates.size()<count:
		push_error("Fork street capacity %d / %d"%[candidates.size(),count])
		return false
	if combat:
		# Spread the first arrivals around the street instead of filling a single ring.
		for i in range(candidates.size()-1,0,-1):
			var j=rng.randi_range(0,i)
			var tmp=candidates[i]
			candidates[i]=candidates[j]
			candidates[j]=tmp
	else:candidates.sort_custom(func(a:Vector3,b:Vector3):return a.distance_squared_to(eye)<b.distance_squared_to(eye))
	candidates.resize(count)
	g.crowd.alive.fill(false)
	if not g.crowd.enabled:g.crowd.toggle()
	g.supply.enabled=false
	g.wave=preload("res://scripts/horde.gd").new()
	g.add_child(g.wave)
	g.wave.fork_streets=true
	# Static street bounds never change when storefronts open.
	var crowd=g.crowd
	crowd.street_mask.resize(crowd.N*crowd.ROWS)
	g.wave.floor_cells.resize(crowd.street_mask.size())
	for k in crowd.street_mask.size():
		var p:Vector3=crowd.point(Vector2i(k%crowd.N,k/crowd.N))
		var edge:float=g.roadbed.edge(p)
		if edge<1.6:g.wave.floor_cells[k]=1
		if edge< -1.4:crowd.street_mask[k]=1
	g._rebuild_grid()
	g.wave.setup(crowd,eye,count,null,candidates)
	return true
