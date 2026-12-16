extends RefCounted
# One-way contacts shared by the street and wave MultiMeshes.
const R=.26
const HEAD=1.76
const BOX_EDGES=[0,1,0,2,0,4,1,3,1,5,2,3,2,6,3,7,4,5,4,6,5,7,6,7]
var bins:Dictionary={}
var rails=[]
var vehicles=[]
var last_poses:Dictionary={}
var first_pose:Dictionary={}
var moving=[]
var solids=[]
var walls=[]
var bays=[]
var pushes:=0
var falls:=0
var pinned:=0
var by_kind:Dictionary={}
var seconds:=1./60.

func setup(props,hard:Array=[],fronts:Array=[],shells:Array=[]):
	bays=shells
	solids=hard
	walls=fronts
	for p in props:
		if p.kind in ["car","bus"]:vehicles.append(p)
		elif p.get("catalog")=="Crowd_barrier":rails.append(p)

func remember(p):
	# A lightweight prop enters the active set only after its first hit.
	first_pose[p.node]=pose_of(p)

func pose_of(p)->Transform3D:
	if p.kind in ["car","bus"]:
		# Ignore the decorative body shake after a vehicle stops.
		return Transform3D(Basis(Vector3.UP,p.yaw),p.origin)
	if p.get("catalog")=="Crowd_barrier":return p.node.get_node("Frame").global_transform
	return p.node.global_transform

func cell(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x*.25),floori(p.y*.25))

func insert(xf:Transform3D,vertices:PackedVector3Array,body:RigidBody3D,kind:String,kg:float,old:Transform3D):
	var points:=PackedVector2Array()
	var low:=INF
	var high:=-INF
	for v in vertices:
		var w:=xf*v
		low=minf(low,w.y)
		high=maxf(high,w.y)
		if body or w.y<=HEAD:points.append(Vector2(w.x,w.z))
	if high<.18 or low>HEAD:return
	# Clip an inclined box to walking height before projecting its footprint.
	# The top of a falling pole must pass overhead until it actually descends.
	if not body and high>HEAD:
		for j in range(0,BOX_EDGES.size(),2):
			var a:=xf*vertices[BOX_EDGES[j]]
			var b:=xf*vertices[BOX_EDGES[j+1]]
			if (a.y>HEAD)==(b.y>HEAD):continue
			var hit:=a.lerp(b,(HEAD-a.y)/(b.y-a.y))
			points.append(Vector2(hit.x,hit.z))
	var poly:=Geometry2D.convex_hull(points)
	if poly.size()<4:return
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:rect=rect.expand(p)
	rect=rect.grow(R+.002)
	var item={"rect":rect,"poly":poly,"body":body,"low":low,"high":high,
		"kind":kind,"kg":kg,"moving":false,"back":Transform3D.IDENTITY,"xf":xf}
	if not body and old!=xf and old.origin.distance_squared_to(xf.origin)<1. and absf(xf.basis.determinant())>.00001:
		item.back=old*xf.affine_inverse()
		item.moving=true
		moving.append(item)
	var a:=cell(rect.position)
	var b:=cell(rect.end)
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			bins.get_or_add(Vector2i(x,y),[]).append(item)

func add_box(p,xf:Transform3D):
	var n:Node3D=p.node
	var kind:String=p.get("catalog",p.kind)
	var size:Vector3=n.get_meta("size",Vector3(2.*p.width,1.,2.*p.length))
	if p.kind in ["car","bus"]:
		kind=n.get_meta("crush_type",p.kind)
		size=Vector3(p.width*2.,size.y,p.length*2.)
	if kind=="Crowd_barrier":size=Vector3(.58,1.14,size.z)
	var box:=AABB(-size*.5 if kind=="Crowd_barrier" else Vector3(-size.x*.5,0.,-size.z*.5),size)
	var corners:=PackedVector3Array()
	for j in 8:corners.append(box.get_endpoint(j))
	var old:Transform3D=last_poses.get(n,first_pose.get(n,xf))
	insert(xf,corners,null,kind,p.get("mass_kg",0.),old)

func prepare(blocks,active:Dictionary={},trees:Array=[],dt:float=1./60.):
	seconds=dt
	for item in moving:item.moving=false
	moving.clear()
	var next:Dictionary={}
	var items=[]
	for b in blocks:
		if not b.broken and not b.fixed:next[b.body]=b.body.global_transform
	for v in vehicles:
		if v.node.visible and not (v.hit and v.profile.all_flat):items.append(v)
	for p in rails:
		if p.node.visible and absf(p.node.get_node("Frame").rotation.z)<1.43:items.append(p)
	for p in active.values():
		if not p.node.visible or p.kind in ["car","bus","tree"] or p.has("heavy_id"):continue
		if p.get("catalog")=="Crowd_barrier" or p.get("split",false):continue
		if p.age<=p.get("duration",.62)+dt:items.append(p)
	for p in trees:
		if p.node.visible and not p.get("split",false):items.append(p)
	for p in items:next[p.node]=pose_of(p)
	if next==last_poses:
		first_pose.clear()
		return
	bins.clear()
	for b in blocks:
		if not b.broken and not b.fixed:
			insert(next[b.body],b.body.feet,b.body,"concrete",b.body.mass,next[b.body])
	for p in items:add_box(p,next[p.node])
	last_poses=next
	first_pose.clear()

func trapped(point:Vector2,item:Dictionary)->bool:
	for box:Rect2 in solids:
		if box.grow(R-.012).has_point(point):return true
	for wall in walls:
		if (not wall.broken or wall.depth<3.) and wall.rect.grow(R-.012).has_point(point):return true
	for bay in bays:
		if bay.depth<3. and bay.rect.grow(R-.012).has_point(point):return true
	for other in bins.get(cell(point),[]):
		if is_same(item,other) or other.kg<20. or other.high<.38 or not other.rect.has_point(point):continue
		var poly:PackedVector2Array=other.poly
		if Geometry2D.is_point_in_polygon(point,poly):return true
		for j in range(1,poly.size()):
			if Geometry2D.get_closest_point_to_segment(point,poly[j-1],poly[j]).distance_squared_to(point)<.24*.24:return true
	return false

func contact_speed(item:Dictionary,q:Vector2,n:Vector3)->float:
	var rb:RigidBody3D=item.body
	if rb:
		var arm:=Vector3(q.x,clampf(.55,item.low,item.high),q.y)-rb.to_global(rb.center_of_mass)
		return n.dot(rb.linear_velocity+rb.angular_velocity.cross(arm))
	if not item.moving:return 0.
	var xf:Transform3D=item.xf
	var height:=clampf(.65,item.low,item.high)
	var falling:=absf(xf.basis.y.normalized().y)<.97
	if falling:
		var axis:=xf.basis.y.normalized()
		var flat:=Vector2(axis.x,axis.z)
		var reach:=(q-Vector2(xf.origin.x,xf.origin.z)).dot(flat)/maxf(.001,flat.length_squared())
		height=clampf(xf.origin.y+reach*axis.y,item.low,minf(item.high,HEAD))
	var at:=Vector3(q.x,height,q.y)
	var delta:Vector3=at-item.back*at
	var speed:=delta.dot(n)/seconds
	if falling and item.kg>=10.:speed=maxf(speed,-delta.y*.72/seconds)
	return speed

func resolve(p:Vector3,src=null,i:int=-1,reactions=null,foot:float=0.,height:float=1.76)->Vector3:
	var point:=Vector2(p.x,p.z)
	var nearby=bins.get(cell(point))
	if nearby==null:return p
	for item in nearby:
		if not item.rect.has_point(point) or item.low>foot+height or item.high<foot:continue
		var poly:PackedVector2Array=item.poly
		var q:=Vector2.ZERO
		var nearest:=INF
		var normal:=Vector2.ZERO
		for j in range(1,poly.size()):
			var edge:=Geometry2D.get_closest_point_to_segment(point,poly[j-1],poly[j])
			var d:=point.distance_squared_to(edge)
			if d<nearest:
				nearest=d
				q=edge
				normal=(poly[j]-poly[j-1]).orthogonal().normalized()
		var inside:=Geometry2D.is_point_in_polygon(point,poly)
		if not inside and nearest>=R*R:continue
		if nearest>.0000001:normal=(point-q).normalized()*(-1. if inside else 1.)
		point=q+normal*(R+.001)
		p.x=point.x
		p.z=point.y
		if not src:continue
		pushes+=1
		var n:=Vector3(normal.x,0.,normal.y)
		var speed:=contact_speed(item,q,n)
		if speed<.055 or item.kg<10.:continue
		# Game response: brief low-speed nudges are survivable in open space.
		var crush:bool=item.kg>=20. and trapped(point,item)
		var strength:=speed*clampf(sqrt(item.kg/55.),.40,1.)
		if not crush and strength<1.55:continue
		src.pos[i]=p
		src.harm.hp[i]=0.
		src.harm.time[i]=0.
		reactions.collapse(src,i,n,0. if crush else minf(6.,strength*.89),true)
		if crush:
			pinned+=1
			# Leave the collapsed actor at the pinch point instead of sliding it through a wall.
			reactions.flying.back().pinned=true
		by_kind[item.kind]=by_kind.get(item.kind,0)+1
		falls+=1
		break
	return p
