extends Node3D
# One-way visual exclusion. Crowd motion never alters a vehicle transform.
const N = 50
const ROWS = 100
const CELL = 2.0
const COUNT = 115
var velocity:=PackedVector3Array()
var reactions
var dividers:=preload("res://scripts/divider_contacts.gd").new()
var harm:=preload("res://scripts/wounds.gd").new(COUNT)
const WALK=preload("res://assets/people/walk.res")
var pos: Array[Vector3] = []
var alive: Array[bool] = []
var heading: Array[float] = []
var walk: Array[float] = []
var street_mask:=PackedByteArray()
var blocked := PackedByteArray()
var field := PackedInt32Array()
var people:=MultiMesh.new()
var instance_node=MultiMeshInstance3D.new()
var last_cell:=Vector2i(-2,-2)
var prior:=PackedInt32Array()
var colors: Array[Color]=[]
var active_count=0
var parked=[]
var batch
var roadbed
var neighbors: Array[PackedInt32Array]=[]

var moving_box:Vector2
var rest_box:Vector2
var rest_dist_sq:float
func configure_contact(settings):
	moving_box=settings.moving_extent()
	rest_box=settings.resting_extent()
	rest_dist_sq=pow(rest_box.length()+.5,2.)

func hits_hull(q:Vector3)->bool:
	return absf(q.x)<moving_box.x and absf(q.z)<moving_box.y

func avoid(q: Vector3, hw: float, hl: float) -> Vector3:
	var dx=hw-absf(q.x)
	var dz=hl-absf(q.z)
	if dx>0.0 and dz>0.0:
		if dx<dz:
			q.x=hw if q.x>=0 else -hw
		else:
			q.z=hl if q.z>=0 else -hl
	return q

func keep_clear(p: Vector3, tank: Node3D, moving: bool) -> Vector3:
	if not moving and p.distance_squared_to(tank.position)<rest_dist_sq:
		var q=tank.to_local(p)
		var adjusted=avoid(q,rest_box.x,rest_box.y)
		if adjusted!=q: p=tank.to_global(adjusted)
	return p

var clock = 0.0
var enabled = true
var rng = RandomNumberGenerator.new()

func setup() -> void:
	rng.seed = 8291
	blocked.resize(N*ROWS)
	field.resize(N*ROWS)
	for i in range(COUNT):
		var p = Vector3.ZERO
		if i < 100:
			if i % 2 == 0:
				p = Vector3(rng.randf_range(3.8,7.3)*(1 if i%4==0 else -1),0,rng.randf_range(-43,43))
			else:
				p = Vector3(rng.randf_range(-43,43),0,rng.randf_range(3.6,7.3)*(1 if i%4==1 else -1))
		else:
			p = Vector3(rng.randf_range(-26,-15),0,rng.randf_range(15,25))
		for trial in 24:
			var valid:=true
			for placed in pos:
				if placed.distance_squared_to(p)<.9:
					valid=false
					break
			if valid:break
			if i>=100:p=Vector3(rng.randf_range(-26,-15),0,rng.randf_range(15,25))
			elif i%2==0:p.z=rng.randf_range(-43,43)
			else:p.x=rng.randf_range(-43,43)
		pos.append(p)
		alive.append(true)
		heading.append(0.0)
		walk.append(rng.randf()*TAU)
	people.transform_format=MultiMesh.TRANSFORM_3D
	people.use_colors=true
	people.use_custom_data=true
	velocity.resize(COUNT)
	people.mesh=WALK
	people.instance_count=COUNT
	people.visible_instance_count=0
	prior.resize(COUNT)
	prior.fill(-1)
	instance_node.multimesh=people
	add_child(instance_node)
	for i in COUNT:
		colors.append([Color(1.6,.91,.72),Color(.68,1.38,1.19),Color(.71,.87,1.58),Color(1.48,1.38,1.25),Color(1.15,1.0,.81)][i%5])

func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x+50.0)/CELL)),0,N-1),clampi(int(floor((p.z+100.0)/CELL)),0,ROWS-1))

func index(c: Vector2i) -> int:
	return c.y*N+c.x

func point(c: Vector2i) -> Vector3:
	return Vector3(c.x*CELL-49.0,0,c.y*CELL-99.0)

func set_blocks(rects: Array) -> void:
	var next:=street_mask.duplicate()
	next.resize(N*ROWS)
	for rect:Rect2 in rects:
		var x0:=clampi(ceili((rect.position.x+49.)/CELL),0,N)
		var x1:=clampi(ceili((rect.end.x+49.)/CELL),0,N)
		var z0:=clampi(ceili((rect.position.y+99.)/CELL),0,ROWS)
		var z1:=clampi(ceili((rect.end.y+99.)/CELL),0,ROWS)
		for z in range(z0,z1):
			for x in range(x0,x1):next[z*N+x]=1
	if not neighbors.is_empty() and next==blocked:return
	clock = 0.0
	last_cell=Vector2i(-2,-2)
	if neighbors.is_empty():
		blocked=next
		neighbors.resize(N*ROWS)
		for k in N*ROWS:_link(k)
		return
	# Only edges INTO a modified cell change. Preserve search tie order.
	var old=blocked
	blocked=next
	for k in N*ROWS:
		if old[k]==blocked[k]:continue
		if k%N<N-1:_link(k+1)
		if k%N>0:_link(k-1)
		if k<N*(ROWS-1):_link(k+N)
		if k>=N:_link(k-N)

func _link(k:int):
	var adjacent=PackedInt32Array()
	if k%N<N-1 and not blocked[k+1]: adjacent.append(k+1)
	if k%N>0 and not blocked[k-1]: adjacent.append(k-1)
	if k<N*(ROWS-1) and not blocked[k+N]: adjacent.append(k+N)
	if k>=N and not blocked[k-N]: adjacent.append(k-N)
	neighbors[k]=adjacent

func _field(target: Vector3) -> void:
	field.fill(-1)
	var start = cell(target)
	var si = index(start)
	if blocked[si] != 0:
		return
	var q:=PackedInt32Array([si])
	field[si] = 0
	var cursor = 0
	while cursor < q.size():
		var k = q[cursor]
		cursor += 1
		for ni:int in neighbors[k]:
			if field[ni]==-1:
				field[ni]=field[k]+1
				q.append(ni)

func step(dt: float, target: Vector3, tank: Node3D, tank_moving: bool) -> void:
	active_count=0
	if not enabled:
		return
	clock -= dt
	if clock <= 0.0 and last_cell!=cell(target):
		last_cell=cell(target)
		_field(target)
		clock = 0.27
	var buckets: Dictionary = {}
	var inverse:=tank.global_transform.affine_inverse()
	var near_player:=not tank_moving and target.distance_squared_to(tank.position)<0.2
	for i in range(COUNT):
		if alive[i]:
			var k = cell(pos[i])
			if not buckets.has(k):
				buckets[k] = []
			buckets[k].append(i)
	for i in range(COUNT):
		if not alive[i]:
			continue
		var p := pos[i]
		var old_pos:=p
		var local:=inverse*p
		if tank_moving and hits_hull(local):
			reactions.run_over(self,i,tank,local)
			continue
		velocity[i]=Vector3.ZERO
		# Interior group is activated by nearby player; no individual rigid bodies.
		if i>=100 and p.distance_to(target)>18.0:
			continue
		active_count+=1
		if harm.time[i]>0. and harm.paused(i,dt):
			pos[i]=dividers.resolve(p,self,i,reactions)
			continue
		var c := cell(p)
		var best := field[index(c)]
		var goal := p
		if best==0:
			goal=target
		elif best>0:
			for ni:int in neighbors[index(c)]:
				if field[ni]>=0 and field[ni]<best:
					goal=point(Vector2i(ni%N,int(ni/N)))
					break
		var v := (goal-p).normalized()
		var repel := Vector3.ZERO
		var room:=1.
		for dx in range(-1,2):
			for dz in range(-1,2):
				var group=buckets.get(c+Vector2i(dx,dz))
				if not group:continue
				for j:int in group:
					if i==j:
						continue
					var diff:=p-pos[j]
					var d2:=diff.length_squared()
					if d2>0.000001 and d2<1.32*1.32:
						var l:=sqrt(d2)
						var closing:float=-v.dot(diff)/l
						if closing>.01:room=minf(room,maxf(0.,l-.94)/maxf(.001,3.1*dt*closing))
						repel += diff/l*maxf(0.,.94-l)
		if near_player and local.length_squared()<rest_dist_sq:
			# Reduce inward pressure at the boundary of a stationary vehicle.
			var gap=maxf(absf(local.x)-rest_box.x,absf(local.z)-rest_box.y)
			v*=clampf(gap*1.5,0.0,1.0)
		var desire := (v*room+repel*3.6).limit_length(1.0)*(1.05+float(i%7)*0.095)
		if batch and batch.frame>0:desire=batch.limit_walk(batch.capacity+i,p,desire,dt)
		var move:=desire*dt
		var px := p+Vector3(move.x,0,0)
		if blocked[index(cell(px))]==0:
			p=px
		var pz := p+Vector3(0,0,move.z)
		if blocked[index(cell(pz))]==0:
			p=pz
		pos[i]=dividers.resolve(keep_clear(p,tank,tank_moving),self,i,reactions)
		if not alive[i]:continue
		velocity[i]=(pos[i]-old_pos)/dt
		if move.length_squared()>0.000001:
			heading[i]=lerp_angle(heading[i],atan2(move.x,move.z),dt*8.0)
			walk[i]+=move.length()*4.3
	_draw()

func _draw() -> void:
	var n=0
	if enabled:
		for i in COUNT:
			if not alive[i]: continue
			var p=pos[i]
			if absf(p.x)>9 and absf(p.z)>7: p.y=.06
			if absf(p.x+20)<9 and absf(p.z-20)<9: p.y=.24
			if roadbed and roadbed.active:p.y+=roadbed.height_at(p)
			var pose=Transform3D(Basis(Vector3.UP,heading[i]).scaled_local(Vector3(1.04,1.005,1.04)),p)
			harm.displayed[i]=harm.pose(i,pose) if harm.time[i]>0. else pose
			people.set_instance_transform(n,harm.displayed[i])
			people.set_instance_custom_data(n,Color(walk[i]/TAU,.31+.03*(i%7),0))
			if prior[n]!=i:
				people.set_instance_color(n,colors[i])
				people.reset_instance_physics_interpolation(n)
				prior[n]=i
			n+=1
	people.visible_instance_count=n

func toggle() -> void:
	enabled=not enabled
	if not enabled:
		people.visible_instance_count=0
		prior.fill(-1)

func counts() -> Vector2i:
	var result = Vector2i.ZERO
	if enabled:
		for i in range(COUNT):
			if alive[i]:
				if i<100:
					result.x+=1
				else:
					result.y+=1
	return result
