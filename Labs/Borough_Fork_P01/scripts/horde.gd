extends Node3D
# Separate crowd batch. Only reads the game, cannot write vehicle state.
const TOTAL:=660
const PACKED:=1200
var dense:=false
var resistance:=true
var mass_scale:=1.
var front_kg:=0.
var back_kg:=0.
var load_ratio:=0.
var front_count:=0
var rear_count:=0

# Only the moving face in contact and its immediate queue contribute.
# Filter over time so individual contacts never gate the drive controller.
func oppose(speed_now:float,throttle:float,brake:bool,dt:float,kg:float)->float:
	var sign_dir:=signf(speed_now if absf(speed_now)>.05 else throttle)
	var mass:=front_kg if sign_dir>0. else back_kg
	var active:=shared.enabled and resistance and sign_dir!=0.
	var target:=smoothstep(.003,.042,mass*mass_scale/maxf(1.,kg)) if active else 0.
	load_ratio=lerpf(load_ratio,target,1.-exp(-dt*(5. if target>load_ratio else 3.6)))
	if not active or brake or throttle*speed_now<0.:return speed_now
	var loss:=load_ratio*(.81+.37*absf(speed_now))*smoothstep(.05,.85,absf(speed_now))
	return move_toward(speed_now,0.,loss*dt)

var velocity:=PackedVector3Array()
var harm=preload("res://scripts/wounds.gd").new(TOTAL)
const STRIDE:=192
const CELL:=1.32
const GAP:=.94
const NEAR:=[-193,-192,-191,-1,0,1,191,192,193]
var people:=MultiMesh.new()
var group:=MultiMeshInstance3D.new()
var pos:=PackedVector3Array()
var speed:=PackedVector3Array()
var facing:=PackedFloat32Array()
var build_width:=PackedFloat32Array()
var pace:=PackedFloat32Array()
var links:=PackedInt32Array()
var phase:=PackedFloat32Array()
var height:=PackedFloat32Array()
var down:=PackedFloat32Array()
var grid:=PackedInt32Array()
var frame:=0
var remaining:=TOTAL
var capacity:=TOTAL
var on_screen:=0
const Crowd=preload("res://scripts/crowd.gd")
var shared:Crowd
var fork_streets:=false
var floor_cells:=PackedByteArray()
var pending_step:=PackedByteArray()
var contact_cells:=PackedInt32Array()


func setup(crowd:Node3D, start:Vector3,count:int=TOTAL,view:Camera3D=null,positions:Array[Vector3]=[]):
	dense=count>TOTAL
	capacity=clampi(count,1,PACKED)
	if dense:harm=preload("res://scripts/wounds.gd").new(capacity)
	remaining=capacity
	shared=crowd
	var rng:=RandomNumberGenerator.new()
	rng.seed=58103
	people.transform_format=MultiMesh.TRANSFORM_3D
	people.use_colors=true
	people.use_custom_data=true
	velocity.resize(capacity)
	people.mesh=crowd.WALK
	people.instance_count=capacity
	add_child(group)
	group.multimesh=people
	grid.resize(STRIDE*384)
	links.resize(capacity+crowd.COUNT)
	crowd.batch=self
	speed.resize(capacity)
	down.resize(capacity)
	if fork_streets:
		pending_step.resize(capacity)
		contact_cells.resize(capacity)
	if not positions.is_empty():
		_fill(positions,start,rng)
		return
	# Staggered, broken front advancing from the intersection and side roads.
	# Rank candidates by depth with a low-frequency wave on the flanks.
	var spots:Array[Vector3]=[]
	var offscreen:Array[Vector3]=[]
	# Stagger rows gently, retaining lateral clearance even at a bend.
	for row in (115 if dense else 96):
		for col in 25:
			var x=(col-12)*1.065+.528*(row%2)+.13*sin(.45*row)+rng.randf_range(-.088,.088)
			if absf(x)>8.46:continue
			var z=(10.5 if dense else -4.35)-row*1.015
			z+=.26*sin(.72*x+.13*row)+.22*sin(.37*x)+rng.randf_range(-.087,.087)
			var p:=start+Vector3(x,0,z)
			if dense and absf(x)<2.27 and absf(z)<3.62:continue
			if absf(p.z)>98. or crowd.blocked[crowd.index(crowd.cell(p))]:continue
			if rng.randf()<.115:continue
			if not crowd.dividers.resolve(p).is_equal_approx(p):continue
			var clear:=true
			for v in crowd.parked:
				var q:Vector3=v.node.to_local(p)
				if absf(q.x)<v.width+.30 and absf(q.z)<v.length+.28:
					clear=false
					break
			if not clear:continue
			if not view:
				for other in crowd.COUNT:
					if crowd.alive[other] and crowd.pos[other].distance_squared_to(p)<.9:
						clear=false
						break
			if not clear:continue
			if view and not dense and (not view.is_position_in_frustum(p+Vector3.UP*1.8) or not view.is_position_in_frustum(p)):
				offscreen.append(p)
			else:spots.append(p)
	# Sort the combined list so a narrow saved camera cannot isolate faraway stragglers.
	if spots.size()<capacity:spots.append_array(offscreen)
	spots.sort_custom(func(a:Vector3,b:Vector3):
		return a.z+2.5*sin(.7*a.x)+1.4*sin(a.x*1.6) > b.z+2.5*sin(.7*b.x)+1.4*sin(b.x*1.6))
	_fill(spots,start,rng)

func _fill(spots:Array[Vector3],start:Vector3,rng:RandomNumberGenerator):
	var palette:=[Color(1.1,.88,.67),Color(.59,.76,.81),Color(.78,.87,1.2),Color(1.6,1.5,1.33),Color(.75,.63,.63),Color(1.48,.66,.53),Color(.65,1,.85)]
	for p:Vector3 in spots:
		var i:=pos.size()
		pos.append(p)
		facing.append(atan2(start.x-p.x,start.z-p.z)+rng.randf_range(-.38,.38))
		phase.append(rng.randf()*5)
		build_width.append(.94+.028*((i*23)%8))
		pace.append(.85+.043*((i*17)%8))
		height.append(1.005) # nominal 1.80 m, retains natural stride bob
		people.set_instance_color(i,palette[rng.randi_range(0,palette.size()-1)])
		if pos.size()==capacity: return
	assert(false,"insufficient crowd space")

func _cell(v:Vector3)->int:
	return clampi(192+floori(v.z/CELL),1,382)*STRIDE+clampi(96+floori(v.x/CELL),1,190)

# Limit closing speed over the interval until this actor next steers.
# Walk every occupant of a nearby cell, including the smaller street batch.
func limit_walk(id:int,p:Vector3,wish:Vector3,horizon:float)->Vector3:
	var cell:=contact_cells[id] if fork_streets and id<capacity else _cell(p)
	var avoid:=Vector3.ZERO
	var pace_limit:=1.
	for offset:int in NEAR:
		var j:=grid[cell+offset]
		while j>=0:
			var other:=j
			j=links[j]
			if other==id:continue
			var d:=p-(pos[other] if other<capacity else shared.pos[other-capacity])
			var r2:=d.length_squared()
			if r2>CELL*CELL:continue
			if r2<.000001:
				d=Vector3.RIGHT*.001 if id>other else Vector3.LEFT*.001
				r2=.000001
			var r:=sqrt(r2)
			d/=r
			var closing:float=-wish.dot(d)
			if closing>.01:
				# A moving queue can follow its leader. A stationary line holds its gap.
				var lead:=velocity[other] if other<capacity else shared.velocity[other-capacity]
				var follow:=clampf(-lead.dot(d),0.,1.15)*.81*smoothstep(GAP-.04,GAP+.07,r)
				pace_limit=minf(pace_limit,(follow+maxf(0.,r-GAP)/maxf(.001,2.*horizon))/closing)
			if r<GAP:
				avoid+=d*(GAP-r)
	return wish*pace_limit+avoid.limit_length(.24)*3.65

func _steer(i:int,p:Vector3,target:Vector3,horizon:float)->Vector3:
	var goal:=target
	var k:int=shared.index(shared.cell(p)) if fork_streets or absf(target.x)>8.6 or absf(p.x)>8.6 else -1
	if k>=0 and shared.field[k]>0:
		for other:int in shared.neighbors[k]:
			if shared.field[other]>=0 and shared.field[other]<shared.field[k]:
				goal=shared.point(Vector2i(other%50,int(other/50)))
				break
	var intent:Vector3=(goal-p).normalized()
	var wish:=intent*(.98+.078*(i%9))
	return limit_walk(i,p,wish,horizon)

func step(dt:float,target:Vector3,tank:Node3D,driving:bool):
	group.visible=shared.enabled
	if not shared.enabled: return
	frame+=1
	grid.fill(-1)
	for id in capacity:
		if down[id]==0.0:
			var cell:=_cell(pos[id])
			if fork_streets:contact_cells[id]=cell
			links[id]=grid[cell]
			grid[cell]=id
	for i in shared.COUNT:
		if shared.alive[i]:
			var cell:=_cell(shared.pos[i])
			links[capacity+i]=grid[cell]
			grid[cell]=capacity+i
	var local:=tank.global_transform.affine_inverse()
	# Ignore untouched streets without one dynamic script call per walker.
	var surface=shared.roadbed
	var blocked:=shared.blocked
	var area:Rect2=surface.area if surface and surface.active else Rect2()
	var contacts:=shared.dividers
	var occupied:=contacts.bins
	var check_props:=not occupied.is_empty()
	var mobile:=shared.moving_box
	var rest:=shared.rest_box
	var damage=shared.reactions
	var inv_dt:=1./dt

	var front_touch=false
	var back_touch=false
	front_kg=0.
	back_kg=0.
	front_count=0
	rear_count=0
	for i in capacity:
		if down[i]>=2.0: continue
		var p:=pos[i]
		var step_dt:=dt
		# Keep all moving-object contacts at 60 Hz. Distant clear road can tick at 30 Hz.
		# Always resolve contact and injured actors now. Carry actual deferred
		# time across a change of tier instead of doubling the boundary step.
		if fork_streets:
			if frame>1 and down[i]==0. and harm.time[i]<=0. and (i+frame)%2!=0 and p.distance_squared_to(target)>64. and (not check_props or not occupied.has(Vector2i(floori(p.x*.25),floori(p.z*.25)))):
				pending_step[i]=1
				continue
			if pending_step[i]:
				step_dt=2.*dt
				pending_step[i]=0
		elif dense and frame>1 and down[i]==0. and harm.time[i]<=0. and p.distance_squared_to(target)>40. and (not check_props or not occupied.has(Vector2i(floori(p.x*.25),floori(p.z*.25)))):
			if (i+frame)%2!=0:continue
			step_dt=dt*2.
		if down[i]==0.0:
			var q:=local*p
			if dense and absf(q.x)<mobile.x+.16:
				var distance:=absf(q.z)-mobile.y
				if distance>=-.18 and distance<3.6:
					var weight:float=(60.+float((i*17)%35))*(1.-smoothstep(.25,3.6,distance))
					if q.z<0.:
						front_kg+=weight
						front_count+=1
						front_touch=front_touch or distance<.64
					else:
						back_kg+=weight
						rear_count+=1
						back_touch=back_touch or distance<.64
			if driving and absf(q.x)<mobile.x and absf(q.z)<mobile.y:
				shared.reactions.run_over(self,i,tank,q)
				continue
			elif harm.time[i]<=0. or not harm.paused(i,dt):
				var stride:=4 if not dense else (6 if q.length_squared()<39. else 12)
				if fork_streets and q.length_squared()>64.:stride=12
				var due:=i%stride==frame%stride
				if due:
					speed[i]=_steer(i,p,target,dt*stride*1.16)
				# Vary stride timing without changing rig height or adding physics bodies.
				var cadence:=.92+.17*sin(phase[i]*TAU+i)
				if i%9==0: cadence*=.78+.22*cos(frame*.043+i)
				var step_v:=speed[i]*step_dt*pace[i]*cadence
				var next:=p+step_v
				if (fork_streets or (absf(next.x)>8.6 and absf(next.z)>6.7)) and blocked[shared.index(shared.cell(next))]!=0:
					next=p
				if not driving and absf(q.x)<rest.x+.15 and absf(q.z)<rest.y+.15:
					next=tank.to_global(shared.avoid(local*next,rest.x,rest.y))
				p=next
				var ds:=p.distance_to(pos[i])
				if ds>.001:
					facing[i]=lerp_angle(facing[i],atan2(step_v.x,step_v.z),step_dt*6.2)
					phase[i]+=ds*.72
		if check_props and down[i]==0. and occupied.has(Vector2i(floori(p.x*.25),floori(p.z*.25))):
			p=contacts.resolve(p,self,i,damage)
			if down[i]>=2.:continue
		var b:=Basis(Vector3.UP,facing[i])
		var h:=height[i]
		velocity[i]=(p-pos[i])*(inv_dt if step_dt==dt else inv_dt*.5)
		pos[i]=p
		if fork_streets:
			# Cell centres > 1.6 m inside road cannot straddle the curb.
			if floor_cells[shared.index(shared.cell(p))]!=0:p.y=surface.paving_height(p)
		else:
			if absf(p.x)>9.0 and absf(p.z)>7.0: p.y=.065
			if absf(p.x+20)<9.0 and absf(p.z-20)<9.0: p.y=.24
		if area.has_point(Vector2(p.x,p.z)):p.y+=surface.height_at(p)
		var pose:=Transform3D(b.scaled_local(Vector3(h*build_width[i],h,h*(.52+.49*build_width[i]))),p)
		harm.displayed[i]=harm.pose(i,pose) if down[i]==0. and harm.time[i]>0. else pose
		people.set_instance_transform(i,harm.displayed[i])
		people.set_instance_custom_data(i,Color(phase[i],.31+.027*(i%8),0))
		if frame==1: people.reset_instance_physics_interpolation(i)

	if not front_touch:front_kg=0.
	if not back_touch:back_kg=0.

func count_in_view(cam:Camera3D)->int:
	on_screen=0
	if shared.enabled:
		for i in capacity:
			if down[i]==0.0 and cam.is_position_in_frustum(pos[i]+Vector3.UP):
				on_screen+=1
	return on_screen
