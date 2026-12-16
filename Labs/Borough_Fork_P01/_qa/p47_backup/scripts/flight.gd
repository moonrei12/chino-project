extends MultiMeshInstance3D
# Only airborne/settling actors occupy this batch. Ground AI never owns a physics body.
var injured:=0
var roadbed
var dividers
var limbs=preload("res://scripts/fall_joints.gd").new()
var motion_rng:=RandomNumberGenerator.new()
const LIMIT=preload("res://scripts/crowd.gd").COUNT+preload("res://scripts/horde.gd").TOTAL
const Shared=preload("res://scripts/common.gd")
var common:Shared
class Air:
	var p:Vector3
	var d:Vector3
	var v:float
	var up:float
	var lift:=0.
	var angle:=0.
	var flat:=0.
	var bounced:=false
	var axis:Vector3
	var roll:float
	var yaw:float
	var pose:Color
	var tint:Color
	var width:float
	var slot:=-1
	var runway:=-1.
	var delay:=0.
	var twist:=0.
	# Visual-only dynamics. Sample once, then integrate on the physics clock.
	var skin_id:=-1
	var burst:=false
	var body_hit:=false
	var pinned:=false
	var compression:=0.
	var center_y:=.87
	var omega:=0.
	var spin_rate:=0.
	var spin_angle:=0.
	var restitution:=0.
	var drag:=0.
	var curl:=0.
	var side:=0.
	var age:=0.
	var rest_time:=0.
	var foot_grip:=0.
	var rebounds:=0
	var contact:=false

	func scatter(rng:RandomNumberGenerator,velocity:Vector3):
		burst=true
		var stride:=sin(pose.r*TAU)
		var offset:=rng.randf_range(-.8,.8)+.2*stride
		var mass:=clampf(width/1.04*rng.randf_range(.88,1.14),.83,1.22)
		var impulse:=v/mass
		var carried:=velocity.slide(Vector3.UP).limit_length(1.7)*.58
		var move:=d.rotated(Vector3.UP,.18*offset)*impulse+carried
		v=move.length()
		d=move.normalized() if v>.001 else d
		axis=Vector3.UP.cross(d.rotated(Vector3.UP,.45*offset)).normalized()
		# A planted foot converts more of the impulse into rotation than lift.
		var planted:=clampf(rng.randf()+.16*absf(stride),0.,1.)
		foot_grip=smoothstep(.58,1.,planted)*rng.randf_range(.34,.72)
		up=minf(5.55,impulse*lerpf(.69,.095,planted))
		omega=lerpf(1.05,3.95,planted)+.12*impulse
		spin_rate=offset*(2.4+.35*impulse)
		restitution=rng.randf_range(.04,.235)
		drag=rng.randf_range(5.8,11.2)
		delay+=rng.randf_range(.0,.095)
		curl=rng.randf_range(.24,.94)
		side=offset
		rest_time=rng.randf_range(.87,1.32)

	func advance(dt:float):
		age+=dt
		if bounced:
			# Damped alignment after a shoulder, back or side landing.
			omega+=((PI*.5-angle)*99.-17.*omega)*dt
			spin_rate*=exp(-drag*dt)
		else:
			omega-=.85*omega*dt
			if angle>1.42:
				omega-=(angle-1.42)*21.*dt
		angle=clampf(angle+omega*dt,0.,2.06)
		spin_angle+=spin_rate*dt
		var support:=.87*absf(cos(angle))+.21*sin(angle)
		if not contact:
			center_y+=up*dt-4.905*dt*dt
			up-=9.81*dt
			if center_y<=support and up<0.:
				var incoming:=-up
				center_y=support
				if not bounced: v*=1.-foot_grip
				bounced=true
				omega=omega*.36+cos(angle)*incoming*1.05
				spin_rate+=side*incoming*.38
				up=incoming*restitution
				# Tangential speed lost depends on normal impulse and grip.
				v=maxf(0.,v-incoming*(drag/9.81)*.72)
				if up>.55 and rebounds<2:
					rebounds+=1
				else:
					contact=true
					up=0.
		if contact:
			center_y=support
			flat+=dt
			v=move_toward(v,0.,drag*dt)
		lift=maxf(0.,center_y-support)
		pose.b=smoothstep(0.,.22,age)*curl*(1.-.42*smoothstep(.0,.45,flat))
		pose.a=.5+.5*side

var flying:Array[Air]=[]
var launched=0
var contacts=0
var landed=0
var peak=0.
var pool=MultiMesh.new()

func setup(mesh,dense:bool=false):
	motion_rng.randomize()
	pool.transform_format=MultiMesh.TRANSFORM_3D
	pool.use_colors=true
	pool.use_custom_data=true
	pool.mesh=mesh
	pool.instance_count=LIMIT
	pool.visible_instance_count=0
	multimesh=pool
	material_override=mesh.surface_get_material(0).duplicate()
	# Skin history uses the original actor index, unlike the packed flight pool.
	limbs.setup(preload("res://scripts/crowd.gd").COUNT+preload("res://scripts/horde.gd").PACKED if dense else LIMIT,material_override)

func _exit_tree():
	limbs.dispose()

func ray(a:Vector3,b:Vector3)->Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,Shared.WORLD))

func launch(src,i:int,d:Vector3,power:float,lag:float=0.,burst:bool=false,body_contact:bool=false):
	var h=src.get("down")!=null
	var p:Vector3=src.pos[i]
	var color:Color
	var pose:Color
	var yaw:float
	var scale_x=1.04
	if h:
		if src.down[i]!=0.: return
		src.down[i]=2.
		src.remaining-=1
		src.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
		src.people.reset_instance_physics_interpolation(i)
		color=src.people.get_instance_color(i)
		pose=Color(src.phase[i],.31+.027*(i%8),0)
		yaw=src.facing[i]
		scale_x=src.build_width[i]
	else:
		if not src.alive[i]: return
		src.alive[i]=false
		color=src.colors[i]
		pose=Color(src.walk[i]/TAU,.31+.03*(i%7),0)
		yaw=src.heading[i]
	if not body_contact: launched+=1
	if flying.size()>=LIMIT: flying.pop_front()
	var spin=Vector3.UP.cross(d).normalized()
	var roll=(float(i%9)-4.)*.11
	var f=Air.new()
	f.p=p
	f.d=d
	f.v=power
	f.up=(2.7+power*.4)*(.82+.053*((i*13)%8))
	f.delay=lag
	f.twist=float((i*7)%13-6)*.29
	f.axis=spin
	f.roll=roll
	f.yaw=yaw
	f.pose=pose
	f.tint=color
	f.width=scale_x
	if burst:
		f.skin_id=i+(preload("res://scripts/crowd.gd").COUNT if h else 0)
		f.scatter(motion_rng,src.velocity[i])
	flying.append(f)

func collapse(src,i:int,normal:Vector3,speed:float,shoved:bool):
	launch(src,i,normal,speed,0.,true,true)
	var f:=flying.back() as Air
	f.delay=0.
	f.body_hit=shoved
	f.up=minf(.82,speed*.12)
	f.omega=3.4+speed*.28+absf(f.side)
	f.restitution=.06
	if shoved:
		f.d=normal
		f.v=speed
		f.axis=Vector3.UP.cross(normal)
		f.foot_grip=0.

# Resolve once at hull entry. Track bands use the same centres as the suspension.
var tossed:=0
var pressed:=0
var hull_speed:=Vector3.ZERO
var yaw_speed:=0.
var hull:Node3D
func motion(body:Node3D,travel:Vector3,angle:float,dt:float):
	hull=body
	hull_speed=travel.slide(Vector3.UP)/dt
	yaw_speed=angle/dt

func run_over(src,i:int,body:Node3D,q:Vector3):
	var outer:=common.moving_extent().x
	var edge:=absf(q.x)
	var side:=1. if q.x>=0. else -1.
	var offset:=body.basis*Vector3(q.x,0.,q.z)
	var surface:=hull_speed+Vector3.UP.cross(offset)*yaw_speed
	var walking:Vector3=src.velocity[i].limit_length(2.)
	var relative:=surface-walking
	var speed:=relative.length()
	var lateral:=body.basis.x*side
	var forward:=surface.normalized() if surface.length_squared()>.001 else -body.basis.z
	var normal:=-body.basis.z if q.z<0. else body.basis.z
	var corner:=smoothstep(1.39,outer,edge)
	if absf(q.z)<common.half_size().y-.24:corner=1.
	normal=normal.lerp(lateral,corner).normalized()
	var closing:=maxf(0.,normal.dot(relative))
	# Outward momentum has to clear the tread before it reaches the contact.
	var outward:=maxf(0.,walking.dot(lateral)+.47*speed*corner+surface.dot(lateral)*.68)
	var clear:=edge+outward*.24>outer+.06
	var under:=absf(edge-1.38)<.39
	var ejected:=clear or (not under and closing>3.7 and edge<.97)
	var before:=flying.size()
	var away:=(forward*.42+normal*.58+lateral*(.5+corner)).normalized()
	launch(src,i,away,maxf(.5,closing*.61+speed*.18),0.,true,true)
	if flying.size()==before:return
	var f:=flying.back() as Air
	f.delay=0.
	f.body_hit=true
	if ejected:
		tossed+=1
		f.up=minf(3.1,.24+speed*.21+closing*.081)
		f.v=minf(9.4,.42*speed+outward*.72+closing*.37)
		f.omega=3.+speed*.155
		f.foot_grip=0.
	else:
		f.v=minf(1.45,speed*.16)
		f.up=0.
		f.d=forward
		f.axis=Vector3.UP.cross(forward).normalized()
		f.spin_rate*=.18
		f.omega=6.+speed*.65
		f.restitution=0.
		f.center_y=.86
		f.contact=true
		f.bounced=true
		f.rest_time=1.72
		f.pinned=under
		if under: pressed+=1

func belt_contact(f:Air,dt:float):
	if hull==null:return
	var local:=hull.to_local(f.p)
	var under:=absf(absf(local.x)-1.38)<.41 and absf(local.z)<2.79
	if not f.pinned and under and f.center_y<.57:
		f.pinned=true
		pressed+=1
	if f.pinned:
		f.compression=move_toward(f.compression,1.,dt*6.8)
		f.v=move_toward(f.v,0.,dt*15.)
		f.up=0.
		f.contact=true
		f.bounced=true
		f.angle=lerpf(f.angle,PI*.5,minf(1.,dt*19.))
		f.center_y=.87*absf(cos(f.angle))+.21*sin(f.angle)

func area(g,point:Vector3,dir:Vector3)->int:
	injured=0
	if not g.crowd.enabled: return 0
	var before=launched
	for src in [g.crowd,g.wave]:
		if not src: continue
		var many=src==g.wave
		var points=src.pos
		for i in points.size():
			if (src.down[i]>0. if many else not src.alive[i]): continue
			var delta:Vector3=points[i]-point
			delta.y=0.
			var r2=delta.length_squared()
			if r2>g.blast.OUTER*g.blast.OUTER: continue
			var away:Vector3=delta.normalized() if r2>.16 else dir
			# Don't affect actors on the far side of an intact facade.
			var a=point-dir*.045
			if r2>.16 and not ray(a,points[i]+Vector3.UP).is_empty(): continue
			var damage=g.blast.roll(sqrt(r2))
			if damage<=0.: continue
			if not src.harm.hurt(i,damage,away):
				injured+=1
				continue
			var strength=damage/180.
			launch(src,i,away,1.9+strength*7.,sqrt(r2)*.012,true)
	return launched-before

func step(dt:float,enabled:bool):
	visible=enabled
	if not enabled: return
	for i in range(flying.size()-1,-1,-1):
		var f=flying[i]
		if f.delay>0.:
			f.delay-=dt
			if f.slot!=i:
				pool.set_instance_transform(i,Transform3D(Basis(Vector3.UP,f.yaw).scaled_local(Vector3(f.width,1.005,1.04)),f.p))
				pool.set_instance_color(i,f.tint)
				pool.set_instance_custom_data(i,f.pose)
				pool.reset_instance_physics_interpolation(i)
				f.slot=i
			continue
		if f.runway<0.:
			var a=f.p+Vector3.UP*.9
			var block=ray(a,a+f.d*18.)
			f.runway=maxf(0.,a.distance_to(block.position)-.32) if block else 18.
		if f.burst:
			var first:bool=not f.bounced
			f.advance(dt)
			if f.body_hit: belt_contact(f,dt)
			elif first and f.bounced: landed+=1
			if f.flat>=f.rest_time:
				flying.remove_at(i)
				continue
		else:
			f.up-=12.5*dt
			f.lift+=f.up*dt
			if f.lift<=0.:
				f.lift=0.
				if not f.bounced:
					f.bounced=true
					f.up=-f.up*.16
					f.v*=.38
					landed+=1
				else:
					f.up=0.
					f.flat+=dt
					f.v=move_toward(f.v,0.,dt*8.)
			if f.flat>.96:
				flying.remove_at(i)
				continue
			f.angle=move_toward(f.angle,PI*.5,(1.76+.18*f.v+.38*f.roll)*dt)
		peak=maxf(peak,f.lift)
		if f.v>.001:
			var dist=minf(f.runway,f.v*dt)
			f.p+=f.d*dist
			f.runway-=dist
			if f.runway<=0.:
				f.omega-=f.v*.43
				f.spin_rate*=.42
				f.v=0.
		if dividers and not f.pinned:
			var bottom:float=maxf(0.,f.center_y-.87) if f.burst else f.lift
			f.p=dividers.resolve(f.p,null,-1,null,bottom,1.74)
		var spin=f.spin_angle if f.burst else f.twist*sin(f.angle)*sin(f.angle)+f.roll*sin(f.angle)
		var rot=Basis(f.axis,f.angle)*Basis(Vector3.UP,f.yaw+spin)
		var floor_y=.24 if absf(f.p.x+20)<9 and absf(f.p.z-20)<9 else (.065 if absf(f.p.x)>9 and absf(f.p.z)>7 else 0.)
		var y:float
		if f.burst:
			y=f.center_y-smoothstep(f.rest_time-.34,f.rest_time,f.flat)*.95
		else:
			y=f.lift+.87*cos(f.angle)+.25*sin(f.angle)-smoothstep(.52,.96,f.flat)*.75
		if roadbed and roadbed.active:floor_y+=roadbed.height_at(f.p)
		var center:=Vector3(f.p.x,floor_y+y,f.p.z)
		var basis=rot.scaled_local(Vector3(f.width,1.005,1.04))
		if f.compression>0.:
			var squash=1.-.58*f.compression
			center.y=floor_y+y*squash
			basis=basis.scaled(Vector3(1.,squash,1.))
		var model=Transform3D(basis,center-basis.y*.87)
		if f.burst and limbs.active:
			limbs.add(f.skin_id,model,f,floor_y+y-f.center_y)
			f.pose.b=float(f.skin_id+2)
		pool.set_instance_transform(i,model)
		if f.burst: pool.set_instance_custom_data(i,f.pose)
		if f.slot!=i:
			pool.set_instance_color(i,f.tint)
			pool.set_instance_custom_data(i,f.pose)
			pool.reset_instance_physics_interpolation(i)
			f.slot=i
	limbs.flush(dt)
	pool.visible_instance_count=flying.size()

# Peak heights in the 24 baked walk frames before the vertex shader's slump.
const HEAD=[1.79102,1.78809,1.78516,1.77930,1.77051,1.76465,1.76465,1.76465,1.76758,1.77734,1.78613,1.79102,1.79102,1.78613,1.77930,1.77441,1.76758,1.76563,1.76367,1.76367,1.76758,1.77637,1.78516,1.79004]
func actor_top(src,i:int,many:bool,p:Vector3)->float:
	var frame:=fposmod(src.phase[i] if many else src.walk[i]/TAU,1.)*24.
	var slump:=.31+(.027*(i%8) if many else .03*(i%7))
	var h:=lerpf(HEAD[int(frame)],HEAD[(int(frame)+1)%24],fmod(frame,1.))-.12*slump
	var floor_y:=.24 if absf(p.x+20)<9 and absf(p.z-20)<9 else ((.065 if many else .06) if absf(p.x)>9 and absf(p.z)>7 else 0.)
	if roadbed and roadbed.active:floor_y+=roadbed.height_at(p)
	var pose:=Transform3D(Basis.IDENTITY,Vector3.UP*floor_y)
	if src.harm.time[i]>0.:pose=src.harm.pose(i,pose)
	return pose.origin.y+pose.basis.y.y*h*(src.height[i] if many else 1.005)

# Interpolate in world space. A top-down overlap alone cannot knock an actor down.
func sweep(g,old_base:Vector3,old_tip:Vector3,base:Vector3,tip:Vector3,dt:float):
	var delta=tip-old_tip
	var shift=base-old_base
	if maxf(delta.length_squared(),shift.length_squared())<pow(common.sweep_min_speed*dt,2.): return
	# Cull the whole batch when even the lowest point clears every road pose.
	var ceiling:=2.01 if minf(minf(tip.x,base.x),minf(old_tip.x,old_base.x))<-10. else 1.84
	if minf(minf(old_base.y,base.y),minf(old_tip.y,tip.y))-.217>ceiling:return
	var axis=(tip-base).slide(Vector3.UP)
	if axis.length_squared()<.001:return
	for src in [g.crowd,g.wave]:
		if not src: continue
		var many=src==g.wave
		var points=src.pos
		for i in points.size():
			var p:Vector3=points[i]
			if p.distance_squared_to(base)>32.: continue
			if (src.down[i]>0. if many else not src.alive[i]): continue
			var t=clampf((p-base).dot(axis)/axis.length_squared(),.09,1.)
			var before=old_base.lerp(old_tip,t)
			var after=base.lerp(tip,t)
			var motion=after-before
			var rate=motion.length()/dt
			if rate<.0001 or rate<common.sweep_min_speed: continue
			var a:=before.slide(Vector3.UP)
			var b:=after.slide(Vector3.UP)
			var closest:=Geometry3D.get_closest_point_to_segment(p,a,b) if a!=b else a
			if closest.distance_squared_to(p)>common.sweep_radius*common.sweep_radius: continue
			var u:=clampf((p-a).dot(b-a)/maxf(.00000001,a.distance_squared_to(b)),0.,1.)
			var surface:=before.lerp(after,u)
			var from_end:float=(1.-t)*axis.length()
			var depth:=.169 if from_end<.6 else (.083 if from_end<2. else (.139 if from_end<3. else .216))
			if surface.y-depth>actor_top(src,i,many,p) or surface.y+depth<0.:continue
			if not ray(base,surface).is_empty():continue
			collapse(src,i,motion.slide(Vector3.UP).normalized(),clampf(rate*.64,.6,4.),true)
			contacts+=1

# Return one shared result for the game overlay and the click event.
func trace(g,origin:Vector3,dir:Vector3,reach:float,actor_gap:float=0.,include_actors:bool=true)->Dictionary:
	# Include only deformable road tiles, not the suspension's vehicle panels.
	var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+dir*reach,Shared.WORLD|4096))
	var limit:float=origin.distance_to(hit.position) if hit else reach
	var barrier=g.concrete.cover(origin,dir,limit)
	if barrier and barrier.distance<limit:
		hit=barrier
		limit=barrier.distance
	var contact=g.blast.closest(g,origin,dir,limit)
	var vehicle=contact.get("prop")
	if not vehicle and hit and hit.collider.has_meta("panel_vehicle"):
		var visual_id=hit.collider.get_meta("panel_vehicle")
		for p in g.crowd.parked:
			if p.node.get_instance_id()==visual_id:
				vehicle=p
				contact.t=limit
				break
	if vehicle!=null:
		limit=contact.t
		hit={}
	var owner_group=null
	var id=-1
	if include_actors and g.crowd.enabled and limit+.00001>=actor_gap:
		for src in [g.crowd,g.wave]:
			if not src: continue
			var many=src==g.wave
			var points=src.pos
			for i in points.size():
				var q:Vector3=points[i]-origin
				q.y=0.
				var along=q.dot(dir)
				if along<0. or along+.00001<actor_gap or along>limit or absf(q.x*dir.z-q.z*dir.x)>.37: continue
				if (src.down[i]>0. if many else not src.alive[i]): continue
				vehicle=null
				owner_group=src
				id=i
				limit=along
	var point=hit.position if id<0 and hit.has("distance") else origin+dir*limit

	return {"vehicle":vehicle,"point":point,"group":owner_group,"id":id,"wall":hit if id<0 else {},"dir":dir,"range":limit}
