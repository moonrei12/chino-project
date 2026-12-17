extends "res://scripts/flight.gd"

func trace(g,origin:Vector3,dir:Vector3,reach:float,actor_gap:float=0.,include_actors:bool=true)->Dictionary:
	var hit=super.trace(g,origin,dir,reach,actor_gap,include_actors)
	if not include_actors or not g.infantry or not g.infantry.swarm:return hit
	var unit=g.infantry.swarm
	for i in unit.units.size():
		var z=unit.units[i]
		if z.hp<=0:continue
		var q=Vector3(z.p.x,origin.y,z.p.y)-origin
		var dist=q.dot(dir)
		if dist<actor_gap or dist>=hit.range or absf(q.x*dir.z-q.z*dir.x)>.37:continue
		hit={"point":origin+dir*dist,"range":dist,"dir":dir,"id":i,"group":unit,"vehicle":null,"wall":{}}
	return hit

func area(g,point:Vector3,dir:Vector3)->int:
	var count=super.area(g,point,dir)
	if not g.infantry:return count
	var unit=g.infantry.swarm
	var p=Vector2(point.x,point.z)
	for i in unit.units.size():
		var z=unit.units[i]
		var distance=z.p.distance_to(p)
		if z.hp<=0 or distance>g.blast.OUTER:continue
		if distance>.4 and not ray(point-dir*.045,g.infantry.level.world(z.p,1.)).is_empty():continue
		var amount=roundi(g.blast.roll(distance))
		if amount<=0:continue
		unit.damage(i,amount,p.direction_to(z.p)*3.)
		if z.hp<=0:count+=1
		else:injured+=1
	unit.noise(p,95.,false)
	return count
