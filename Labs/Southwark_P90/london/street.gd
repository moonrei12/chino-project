extends "res://scripts/station.gd"

var district
var traffic=[]
var hull=[]
const ROAD=deg_to_rad(38.5)

func at(x,z,bearing=ROAD):
	return Vector2(x,z).rotated(-bearing)

func height(p):
	return district.roadbed.paving_height(Vector3(p.x,0.,p.y))

func floor_name(_p):
	return "LONDON   /   BOROUGH"

func near_blackout(_p,_margin):
	return false

func build():
	# Hidden low-cost ray surfaces for the weapon laser. The rendered street
	# stays outside this subtree so the station's ray baker skips the city.
	hide()
	block(Vector3(0,-.052,0),Vector3(125,.10,125),"121212")
	for node in district.get_children():
		if not node.has_meta("crush_type"):continue
		var size=node.get_meta("size")
		var c=node.position
		traffic.append([Vector2(c.x,c.z),node.rotation.y,Vector2(size.x,size.z)*.5])
		block(c+Vector3.UP*size.y*.5,size,"131313").rotation.y=node.rotation.y
		for tag in node.find_children("*","Label3D",true,false):tag.hide()
	rebuild()

func park(p,angle,parked):
	hull=[p,angle,Vector2(1.80,3.14)] if parked else []
	rebuild()

func rebuild():
	paths.clear()
	nav.clear()
	for x in range(-45,36):
		for z in range(-43,41):
			if clear(Vector2(x,z),.40):nav[Vector2i(x,z)]=true
	revision+=1

func in_box(p,r,b):
	var a=(p-b[0]).rotated(b[1]).abs()-b[2]
	return maxf(a.x,a.y)<r

func open_road(p,r):
	if p.dot(at(0,1))>41.45-r or p.dot(at(0,-1,deg_to_rad(62.5)))>42.45-r or p.dot(at(0,-1,deg_to_rad(2.5)))>42.45-r:return false
	return district.roadbed.edge(Vector3(p.x,0,p.y))>r-1.85

func clear(p:Vector2,r:float):
	if not open_road(p,r):return false
	for b in traffic:
		if in_box(p,r,b):return false
	return hull.is_empty() or not in_box(p,r,hull)

func across(a,b,pad,box):
	var u=(a-box[0]).rotated(box[1])
	var v=(b-box[0]).rotated(box[1])
	var extent=box[2]+Vector2.ONE*pad
	var d=v-u
	if minf(u.x,v.x)>extent.x or maxf(u.x,v.x)<-extent.x or minf(u.y,v.y)>extent.y or maxf(u.y,v.y)<-extent.y:return false
	return absf(u.cross(d))<=extent.x*absf(d.y)+extent.y*absf(d.x)

func line(a:Vector2,b:Vector2,pad=0.,_eye_level=false):
	for box in traffic:
		if across(a,b,pad,box):return false
	if not hull.is_empty() and across(a,b,pad,hull):return false
	var steps=ceili(a.distance_to(b)/1.25)
	for i in range(1,steps):
		if not open_road(a.lerp(b,float(i)/steps),pad):return false
	return true

func positions(count):
	# Leave the lineup quiet. The approach to the fork and both branches
	# contain staggered encounters. Keep the same per-stage count as F6.
	var result=[]
	var focus=at(0,19)
	var choices=[]
	for k in nav:
		var p=Vector2(k)
		if p.distance_to(focus)<16. or p.dot(at(0,1))>4.:continue
		if not party.is_empty() and party.any(func(m):return p.distance_to(m.p)<8.):continue
		if district.roadbed.edge(Vector3(p.x,0,p.y))<.35:continue
		choices.append(p)
	var rng=RandomNumberGenerator.new()
	rng.seed=3219
	while result.size()<count and not choices.is_empty():
		var idx=rng.randi_range(0,choices.size()-1)
		var p=choices[idx]
		choices[idx]=choices.back()
		choices.pop_back()
		if result.any(func(other):return other.distance_squared_to(p)<3.5):continue
		result.append(p)
	return result if result.size()==count else []
