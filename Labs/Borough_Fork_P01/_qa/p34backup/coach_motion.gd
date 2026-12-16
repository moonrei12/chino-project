extends RefCounted
# Passive game prop. Only this small set of vehicles needs a moving blocker.
const GRAVITY=9.81
const Shared=preload("res://scripts/common.gd")
var mass_kg:float
var p:Dictionary
var body:StaticBody3D
var heavy:bool
var impact_speed=0.
var launch_speed=0.
var blast_speed=0.
var last_impulse=0.

var axis=Vector3.ZERO
var velocity=0.
var angular=0.
var pressure=false
var damage=0.
var slides=0.
var events=0
var blocked=false
var friction=.58
var query=PhysicsShapeQueryParameters3D.new()
var prop_shape=BoxShape3D.new()
var hit_age=1.
var impact_pitch=Vector2.ZERO


func _init(item:Dictionary):
	p=item
	heavy=p.kind=="bus"
	body=p.profile.form.body
	mass_kg=p.profile.spec.contact.moving_kg
	p.mass_kg=mass_kg
	friction=p.profile.spec.contact.friction
	prop_shape.size=p.node.get_meta("size")
	query.shape=prop_shape
	query.exclude=[body.get_rid()]
	query.collision_mask=Shared.DRIVE

func prepare(g):
	if heavy or g.on_foot or g.balance.rigid or p.profile.all_flat: return
	var delta=g.tank.position-p.origin
	if delta.length_squared()>144.: return
	if pressure or velocity>.08: return
	var profile=p.profile
	# Once underneath, retain the ride until the two footprints separate.
	if p.hit and g._overlap(p,-delta,g.tank.rotation.y,.12): return
	var frame=Basis(Vector3.UP,-p.yaw)
	var local=frame*delta
	var heading=frame*(-g.tank.basis.z)
	var toe=g.terrain.front if heading.dot(local)<0. else g.terrain.rear
	# Compliant panels yield before the rigid tread reaches the sill.
	var reach=toe+minf(.22,.19*g.load_ratio)
	var ride=profile.entry(local,heading,reach,g.load_ratio)
	if p.hit and not ride:
		g.wrecks.erase(p)
		p.hit=false
	if p.rule.climb==ride: return
	p.rule.climb=ride
	p.rule.block=not ride
	p.rule.mode="ride" if ride else "push"
	body.collision_layer=32 if ride else Shared.HARD
	p.solid=null if ride else body
	body.force_update_transform()

func push_hit(g,collision,arrival:float)->float:
	var normal=collision.get_normal()
	normal.y=0.
	normal=normal.normalized()
	var f=-g.tank.basis.z*signf(arrival)
	var dot=f.dot(-normal)
	if dot<.08: return 0.
	if pressure and axis.dot(-normal)>.90:
		if blocked: return 0.
		return signf(arrival)*minf(absf(arrival),velocity/dot)
	var closing=maxf(0.,absf(arrival)*dot-velocity*axis.dot(-normal))
	if closing<.001: return 0.
	var previous=velocity*axis.dot(-normal)
	axis=-normal
	pressure=true
	blocked=false
	var local_axis=Basis(Vector3.UP,-p.yaw)*axis
	friction=p.profile.spec.contact.friction*lerpf(1.,1.28,absf(local_axis.x))
	var lever=(g.tank.position-p.origin).cross(axis).y
	var radius=p.length if absf(local_axis.x)>.65 else p.width
	lever=clampf(lever,-radius*.68,radius*.68)
	var inertia=mass_kg*(p.width*p.width+p.length*p.length)/3.
	var inv=1./g.inertia.mass_kg+1./mass_kg+lever*lever/inertia
	var impulse=closing/inv
	impact_speed=closing
	last_impulse=impulse
	velocity=maxf(0.,previous+impulse/mass_kg)
	launch_speed=velocity
	angular=clampf(angular+lever*impulse/inertia,-.70,.70)
	var severity=clampf(impulse*closing*.5/(mass_kg*57.),.015,.84)
	damage=minf(1.,damage+severity)
	var spot=p.node.to_local(collision.get_position())
	spot.y=0.
	p.profile.scar(spot,damage*.69,true)
	body.set_meta("dented",true)
	events+=1
	g.blocked_impacts+=1
	if severity>.045:
		throw_trim(g,p.node.to_global(spot)+Vector3.UP,closing)
		g.motors.fold(true,arrival)
	return signf(arrival)*maxf(0.,absf(arrival)-impulse*dot/g.inertia.mass_kg)

# Reuse the game's bounded fragment pool. Restore the original mesh on return.
static var splinters:Array=[]
static var glints:Array=[]
func glass_chip(g,f,i):
	if splinters.is_empty():
		for k in 3:
			var mesh=ArrayMesh.new()
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.52,0,-.32),Vector3(.31,0,-.5),Vector3(.48,0,-.13+.18*k),Vector3(-.43+.19*k,0,.56)])
			a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
			a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			splinters.append(mesh)
			var mat=StandardMaterial3D.new()
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			mat.albedo_color=Color(["51717a","a3babb","769497"][k])
			mat.metallic=.53
			mat.roughness=.18
			glints.append(mat)
	var node=f.node
	f.base_mesh=node.mesh
	node.mesh=splinters[i%3]
	node.material_override=glints[i%3]
	var r=g.rng.randf_range(.035,.12)
	node.scale=Vector3(r*.61,r,r*g.rng.randf_range(.77,1.82))
	node.rotation=Vector3(i*1.5,i*2.4,i*.43)
	node.reset_physics_interpolation()
	f.life=g.rng.randf_range(.72,1.42)
	f.v*=g.rng.randf_range(.72,1.42)
	f.v.y+=g.rng.randf_range(.55,2.18)

func throw_trim(g,center:Vector3,closing:float,along=axis):
	var first=g.fragments.size()
	g._burst(center,7,Color("a0bdca"),true)
	var speed=minf(7.,closing*.46*sqrt(2600./mass_kg))
	for i in range(first,g.fragments.size()):
		var f=g.fragments[i]
		var a=TAU*(i-first)/7.
		f.v=(along*.50+Vector3(cos(a),.74,sin(a)))*speed
		f.initial=center
		f.car=p
		f.life=1.65
		if p.profile.wren:glass_chip(g,f,i)

func kick(direction:Vector3,power:float):
	if p.hit or power<=0.: return
	var flat=Vector3(direction.x,0.,direction.z).normalized()
	if flat.is_zero_approx(): return
	# Authored game effect. Velocity comes from the current prop mass.
	blast_speed=minf(5.2,power*5.04*pow(1500./mass_kg,.81))
	var v=axis*velocity+flat*blast_speed
	axis=v.normalized()
	velocity=minf(v.length(),9.)
	pressure=false
	blocked=false
	angular=clampf(angular+.105*blast_speed,-.6,.6)

func hit(g,collision,arrival:float)->float:
	if not heavy: return push_hit(g,collision,arrival)
	var normal=collision.get_normal()
	normal.y=0.
	normal=normal.normalized()
	var forward=-g.tank.basis.z*signf(arrival)
	var projection=forward.dot(-normal)
	if pressure and axis.dot(-normal)>.88:
		if velocity<.03 or blocked: return 0.
		return signf(arrival)*minf(absf(arrival),velocity/maxf(.1,projection))
	var closing=absf(arrival)*projection-velocity*axis.dot(-normal)
	if projection<.12 or closing<.38: return 0.
	var previous_axis=axis
	axis=-normal
	pressure=true
	blocked=false
	var kg=g.inertia.mass_kg
	var local_axis=p.node.basis.inverse()*axis
	friction=lerpf(.58,.76,absf(local_axis.x))
	var origin=g.tank.position-p.origin
	var arm=origin-axis*origin.dot(axis)
	# Use the centre of the contact patch instead of a random collider corner.
	var reach=p.length if absf(local_axis.x)>.65 else p.width
	arm=arm.limit_length(reach*.91)
	var torque=arm.cross(axis).y
	var inv_mass=1./kg+1./mass_kg+torque*torque/(mass_kg*10.)
	var impulse=.80*closing/inv_mass
	impact_speed=closing
	last_impulse=impulse
	velocity=clampf(velocity*maxf(0.,previous_axis.dot(axis))+impulse/mass_kg,0.,8.)
	launch_speed=velocity
	angular=clampf(angular+torque*impulse/(mass_kg*10.),-.43,.43)
	var severity=clampf(impulse/95000.,.025,1.)
	var spot=g.tank.position+axis*(g.hull_col.shape.size.z*.5)
	var point=p.node.to_local(spot)
	point.x=clampf(point.x,-p.width,p.width)
	point.z=clampf(point.z,-p.length,p.length)
	if absf(local_axis.x)>.65: point.x=-signf(local_axis.x)*p.width
	else: point.z=-signf(local_axis.z)*p.length
	point.y=1.35
	damage=clampf(damage+severity*.62,0.,1.)
	p.profile.dent(point,local_axis,severity)
	hit_age=0.
	impact_pitch=Vector2(local_axis.z,-local_axis.x)*severity
	events+=1
	g.blocked_impacts+=1
	body.set_meta("dented",true)
	var world=p.node.to_global(point)
	if severity>.09:
		throw_trim(g,world,closing)
		g._burst(world-Vector3.UP*.49,2+int(severity*4),Color("92282a"),false,-axis*.35)
		g.motors.fold(true,arrival)
	return signf(arrival)*minf(absf(arrival),velocity/maxf(.12,projection))

func _clear(g,pose:Transform3D)->bool:
	var center=pose.origin
	query.transform=pose
	query.motion=Vector3.ZERO
	query.collision_mask=Shared.DRIVE|Shared.TANK
	if not g.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	if g.on_foot:
		var foot=pose.affine_inverse()*g.foot.position
		if absf(foot.x)<p.width+.33 and absf(foot.z)<p.length+.33: return false
	for other in g.crowd.parked:
		if other==p or other.solid!=null or (other.hit and other.profile.all_flat): continue
		if other.node.position.distance_squared_to(center)>100.: continue
		var delta=other.node.position-center
		var separate=false
		for a in [pose.basis.x,pose.basis.z,other.node.basis.x,other.node.basis.z]:
			var span=p.width*absf(pose.basis.x.dot(a))+p.length*absf(pose.basis.z.dot(a))
			span+=other.width*absf(other.node.basis.x.dot(a))+other.length*absf(other.node.basis.z.dot(a))
			if absf(delta.dot(a))>span:
				separate=true
				break
		if not separate: return false
	return true

func touching(g)->bool:
	# The body is swept first, then the hull consumes the remaining tick.
	# Allow two substeps and the solver skin before ending this impact.
	var allowance=2.*g.SPEED/Engine.physics_ticks_per_second+.027
	return g._overlap(p,p.origin-g.tank.position,g.tank.rotation.y,allowance)

func step(g,dt:float):
	if velocity>0. or (pressure and not heavy and not blocked):
		_slide(g,dt)
	if heavy and hit_age<.84:
		hit_age+=dt
		var oscillation=.056*sin(12.*hit_age)*exp(-4.8*hit_age) if hit_age<.84 else 0.
		p.node.basis=body.basis*Basis.from_euler(Vector3(impact_pitch.x,0,impact_pitch.y)*oscillation)
	if pressure and (g.on_foot or (-g.tank.basis.z*g.speed).dot(axis)<-.03 or not touching(g)):
		pressure=false

func _slide(g,dt:float):
	var drive=-g.tank.basis.z*g.speed
	var closing=drive.dot(axis)
	if pressure and (g.on_foot or closing<-.01 or not touching(g)):
		pressure=false
	var braking=GRAVITY*(friction+.40*damage+.24*smoothstep(.05,1.4,slides))
	# A coupled contact shares inertia; a released prop slides freely to rest.
	var decel=braking
	if pressure:
		var available=clampf(g.inertia.accel*g.inertia.mass_kg*.42,0.,38000.)
		decel=maxf(.48,(mass_kg*braking-available)/(mass_kg+g.inertia.mass_kg))
	if not heavy:
		var resistance=GRAVITY*friction*(1.+.26*damage)
		decel=resistance
		if pressure and not blocked:
			# A coupled vehicle can keep moving under sustained pressure,
			# but the driving hull pays for the displaced mass and road drag.
			var kg=g.inertia.mass_kg
			var drive_force=maxf(0.,g.inertia.drive_force*(-g.tank.basis.z).dot(axis))
			var accel=(drive_force-kg*.26-mass_kg*resistance)/(kg+mass_kg)
			if drive_force<=0.:
				accel=(minf(0.,g.inertia.accel)*kg-mass_kg*resistance)/(kg+mass_kg)
				if closing<.005: accel=-resistance
			decel=-clampf(accel,-resistance,1.8)
	var next=minf(g.SPEED,maxf(0.,velocity-decel*dt))
	var dist=(velocity+next)*.5*dt
	var pose=body.global_transform
	pose.origin=p.origin+Vector3.UP*p.profile.half.y
	query.collision_mask=Shared.DRIVE
	query.transform=pose
	query.motion=axis*dist
	var sweep=g.get_world_3d().direct_space_state.cast_motion(query)
	var safe=sweep[0] if sweep.size() else 0.
	dist*=safe
	pose.origin+=axis*dist
	var rot=pose
	rot.basis=Basis(Vector3.UP,angular*dt)*pose.basis
	if _clear(g,rot):
		pose=rot
	elif _clear(g,pose):
		angular=0.
	else:
		dist=0.
		safe=0.
	if dist>0.:
		var root_pose=pose
		root_pose.origin.y=p.profile.form.dy
		body.global_transform=root_pose
		body.force_update_transform()
		p.origin=Vector3(pose.origin.x,0.,pose.origin.z)
		p.node.position=p.origin
		p.node.basis=pose.basis
		p.yaw=pose.basis.get_euler().y
		slides+=dist
		g._push_props(p,axis,velocity)
	angular=move_toward(angular,0.,.65*dt)
	blocked=safe<.9999
	velocity=0. if blocked else next
	if velocity<=0.:
		angular=0.

# Only small street vehicles use the four tyre samples. Tall fixed blockers
# retain their own contact and sway rules. Keep the traffic solver in XZ.
var road_pose:=Vector3.ZERO
func follow_road(road,dt:float):
	if heavy or not road.active:return
	var frame:=Basis(Vector3.UP,p.yaw)
	var x:float=p.width*.78
	var z:float=p.length*.65
	var u:=frame.x*x
	var v:=frame.z*z
	var fl:float=road.height_at(p.origin-u-v)
	var fr:float=road.height_at(p.origin+u-v)
	var bl:float=road.height_at(p.origin-u+v)
	var br:float=road.height_at(p.origin+u+v)
	if fl==0. and fr==0. and bl==0. and br==0. and road_pose==Vector3.ZERO:return
	var target:=Vector3(atan((fl+fr-bl-br)/(4.*z)),(fl+fr+bl+br)*.25,atan((fr+br-fl-bl)/(4.*x)))
	road_pose=road_pose.lerp(target,1.-exp(-dt*10.))
	if road_pose.length_squared()<.0000001:road_pose=Vector3.ZERO
	p.node.basis=frame*Basis.from_euler(Vector3(road_pose.x,0.,road_pose.z))
	p.node.position.y=road_pose.y
	body.transform=Transform3D(p.node.basis,p.node.position+p.node.basis.y*p.profile.form.dy)