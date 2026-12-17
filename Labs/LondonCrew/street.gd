extends "res://squad/p90/street.gd"

var vehicles=[]
var dirty=false
var eye_height=1.68
var scan_eye=Vector3.INF
var scan_frame=-100
var scan_revision=-1
var scan_dirs=PackedVector3Array()

# Layer 32 includes the individual crushable car panels. Never include
# the old single-person controller, whose capsule still follows the leader.
func sight_ray(a,b):
	return PhysicsRayQueryParameters3D.create(a,b,district.HARD|district.WALL|district.TANK|32|4096)

func sight_line(a:Vector2,b:Vector2):
	if a.distance_squared_to(b)<.0001:return true
	return get_world_3d().direct_space_state.intersect_ray(sight_ray(world(a,eye_height),world(b,eye_height))).is_empty()

# Cache a full circle. Rotating in place only changes the shader's heading.
# Sample every degree, refining the two sides of silhouette discontinuities.
func trace_visibility(pos,row,radius):
	var origin=world(pos,eye_height)
	var frame=Engine.get_physics_frames()
	if scan_revision==revision and scan_eye.distance_squared_to(origin)<.0004 and frame-scan_frame<9:return false
	if scan_dirs.is_empty():
		for i in row.size()-1:
			var dir=Vector2.from_angle(TAU*i/(row.size()-1)-PI)
			scan_dirs.append(Vector3(dir.x,0.,dir.y)*radius)
	var space=get_world_3d().direct_space_state
	var query=sight_ray(origin,origin+scan_dirs[0])
	var count=scan_dirs.size()
	for i in range(0,count,2):
		query.to=origin+scan_dirs[i]
		var hit=space.intersect_ray(query)
		row[i]=origin.distance_to(hit.position) if hit else radius
	row[count]=row[0]
	for i in range(1,count,2):
		if absf(row[i-1]-row[i+1])<.24:
			row[i]=.5*(row[i-1]+row[i+1])
		else:
			query.to=origin+scan_dirs[i]
			var hit=space.intersect_ray(query)
			row[i]=origin.distance_to(hit.position) if hit else radius
	scan_eye=origin
	scan_revision=revision
	scan_frame=frame
	return true

func height(p):
	var point=Vector3(p.x,0,p.y)
	return district.roadbed.paving_height(point)+district.roadbed.height_at(point)

func build():
	hide()
	block(Vector3(0,-.052,0),Vector3(125,.10,125),"121212")
	for node in district.get_children():
		if not node.has_meta("crush_type"):continue
		var size=node.get_meta("size")
		var box=[Vector2(node.position.x,node.position.z),node.rotation.y,Vector2(size.x,size.z)*.5]
		traffic.append(box)
		vehicles.append([node,box])
	rebuild()

func sync_vehicles():
	for entry in vehicles:
		var node=entry[0]
		var box=entry[1]
		var p=Vector2(node.position.x,node.position.z)
		if p.distance_squared_to(box[0])<.0001 and absf(box[1]-node.rotation.y)<.002:continue
		box[0]=p
		box[1]=node.rotation.y
		dirty=true
	if dirty and Engine.get_physics_frames()%24==0:
		rebuild()
		dirty=false

# Sweep in the vehicle's local XZ plane. Splitting a diagonal displacement
# into world X then Z causes alternating blocked/free steps on a rotated side.
const SKIN=.0003
func contact(p:Vector2,step:Vector2,box,r:float,reach:float)->Vector3:
	var offset:Vector2=p-box[0]
	var half:Vector2=box[2]+Vector2.ONE*r
	if offset.length_squared()>2.*pow(maxf(half.x,half.y)+reach,2.):return Vector3.ZERO
	var q=offset.rotated(box[1])
	var v=step.rotated(box[1])
	var enter=-INF
	var leave=INF
	var axis=0
	for k in 2:
		if absf(v[k])<.0000005:
			if absf(q[k])>=half[k]:return Vector3.ZERO
			continue
		var a=(-half[k]-q[k])/v[k]
		var b=(half[k]-q[k])/v[k]
		if minf(a,b)>enter:
			enter=minf(a,b)
			axis=k
		leave=minf(leave,maxf(a,b))
	if enter>=leave or leave<=0. or enter>1.:return Vector3.ZERO
	# A moving car can overlap an actor. Always permit motion out of it.
	if enter<0.:
		var gaps=half-q.abs()
		axis=0 if gaps.x<gaps.y else 1
		if q[axis]*v[axis]>=0.:return Vector3.ZERO
	var normal=Vector2.ZERO
	normal[axis]=-signf(v[axis])
	normal=normal.rotated(-box[1])
	return Vector3(normal.x,normal.y,maxf(0.,enter))

func slide(p:Vector2,d:Vector2,r=.32):
	for iteration in 3:
		var length=d.length()
		if length<.000001:break
		var first=Vector3.ZERO
		for i in traffic.size()+(0 if hull.is_empty() else 1):
			var box=traffic[i] if i<traffic.size() else hull
			var hit=contact(p,d,box,r,length)
			if hit!=Vector3.ZERO and (first==Vector3.ZERO or hit.z<first.z):first=hit
		if first==Vector3.ZERO:
			if open_road(p+d,r):return p+d
			return super.slide(p,d,r)
		var normal=Vector2(first.x,first.y)
		var stop=p+d*first.z
		# Leave a sub-millimetre margin on initial contact only.
		var margin=minf(SKIN,maxf(0.,-d.dot(normal)*first.z))
		stop+=normal*margin
		if not open_road(stop,r):break
		p=stop
		var tangent=d.slide(normal)
		var ratio=tangent.length()/length
		if ratio<.001:break
		# Keep a grazing walk at its intended pace, but never turn a head-on
		# input into a sideways dash or accelerate around a second obstacle.
		var amount=lerpf(ratio,1.,smoothstep(.35,.80,ratio)) if iteration==0 else ratio
		d=tangent.normalized()*length*amount*(1.-first.z)
	return p

# Match the pedestrian cutout in cover_view.gd. Only camera picking may
# skip a faded facade. Muzzle, laser, visibility and movement keep solid walls.
func cutaway(hit,eye:Vector3,dir:Vector3)->bool:
	var center=district.walker.global_position+Vector3.UP
	var body=hit.collider
	if hit.position.y<=center.y+.36 or not body is StaticBody3D:return false
	var owner_id=body.get_meta("upper_owner",0)
	if body.get_parent().has_meta("screen_wall"):
		owner_id=body.get_parent().get_instance_id()
	if body.has_meta("outer_bay"):
		var front=district.facades.faces[body.get_meta("outer_bay")].get("apex")
		if is_instance_valid(front):owner_id=front.get_instance_id()
	var axis=district.camera.global_basis.z
	var pivot=center+Vector3.UP*1.45
	var depth=dir.dot(axis)
	if absf(depth)<.0001:return false
	var radius=(eye+dir*((pivot-eye).dot(axis)/depth)).distance_to(pivot)
	for section in district.cover.candidates:
		if section.mix<=0. or radius>=section.radius or not is_instance_valid(section.root):continue
		if owner_id:
			if section.root.get_instance_id()!=owner_id:continue
		elif not section.box.grow(.15).has_point(section.root.to_local(hit.position)):continue
		return true
	# At a seam the neighboring roof may not have faded yet. A street
	# point in the opening must still be reachable from the leader's eyes.
	if radius>6.8 or dir.y>=-.001:return false
	if not owner_id and not body.has_meta("outer_bay") and body.get_meta("catalog","")!="BuildingCore" and not body.has_meta("blockout"):return false
	var floor_at=eye-dir*(eye.y/dir.y)
	var to=Vector2(floor_at.x,floor_at.z)
	return open_road(to,.0) and sight_line(Vector2(center.x,center.z),to)

func street_hit(a:Vector3,b:Vector3,camera_pick:bool)->Dictionary:
	var ray=PhysicsRayQueryParameters3D.create(a,b,district.HARD|district.WALL|4096)
	ray.exclude=district.surface_hits.ignore_proxy
	var space=get_world_3d().direct_space_state
	var solid=space.intersect_ray(ray)
	if camera_pick and solid:
		var excluded=ray.exclude.duplicate()
		var dir=a.direction_to(b)
		while solid and cutaway(solid,a,dir):
			if solid.rid in excluded:break
			excluded.append(solid.rid)
			ray.exclude=excluded
			solid=space.intersect_ray(ray)
	var result={}
	if solid:
		# Window/trim meshes may be recessed from the coarse facade collider.
		result=district.surface_hits.wall_hit(solid,a.direction_to(b))
		b=result.point
	if b.y<.14 and a.y>b.y+.01:
		# Match the raised pavement visible in the depth buffer.
		var road_y=height(Vector2(b.x,b.z))
		if road_y>b.y:
			b=a.lerp(b,clampf((a.y-road_y)/(a.y-b.y),0.,1.))
			result={"type":"street","point":b,"normal":Vector3.UP}
	# The navigation boxes can be smaller than the windows or offset from them.
	# vehicle_hit already rejects segments outside the mesh AABB.
	for car in district.crowd.parked:
		if not is_instance_valid(car.node) or not car.node.is_visible_in_tree():continue
		var hit=district.surface_hits.vehicle_hit(car,a,b)
		if hit:
			result=hit
			b=hit.point
	return result

func vehicle_stop(a:Vector3,b:Vector3,camera_pick=false)->Vector3:
	return street_hit(a,b,camera_pick).get("point",b)

func park(p,angle,parked):
	super.park(p,angle,parked)
	dirty=false
