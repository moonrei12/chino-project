extends RefCounted
# Contact forces for the virtual vehicle. The flat dry corridor takes the
# original fast path. All quantities here are SI, in the yaw frame of the hull.
var course:=0
var patches=[]
var side_v:=0.
var bias:=0.
var grip:=Vector2.ONE
var load_share:=Vector2(.5,.5)
var contact:=Vector2.ONE
var slip:=Vector2.ZERO
var belly:=0.
var roll_margin:=0.
var lateral_g:=0.
var paving:=.52
var sliding:=false
var base_grip:=.50
var active:=false
var mode:="GRIP"
var rigid:RigidBody3D
var peak_roll:=0.
var impact:=0.
var air_time:=0.
var touchdown:=false
var tipped:=false
var recovery:=0.
var last_vertical:=0.
var release_height:=0.
var cam_y:=0.
var waiting:=false

func setup(g,code:int):
	course=code
	var road=g.terrain
	match code:
		21,26:
			road.label="CROSS SLOPE   /   "+("WET" if code==21 else "DRY")
			road.add_deck(g,Vector3(-3.8,0,40),14.,6.,.55,2.05,-PI/2.,code==21,8.)
			var concrete_mu=g.common.wet_concrete_grip if code==21 else g.common.concrete_grip
			patches.append([Rect2(-3.8,25,12.55,22.),concrete_mu])
			g.tank.position=Vector3(0,0,40.5)
			waiting=true
			grip=Vector2.ONE*concrete_mu
		27,28:
			road.label=("WET" if code==27 else "DRY")+" ASPHALT"
			if code==27: paint_strip(g,Rect2(-5.4,6.,10.8,40.))
			g.tank.position=Vector3(0,0,42)
		22:
			road.label="SPLIT GRIP"
			paint_strip(g,Rect2(-3.1,23.,3.1,17.))
			g.tank.position=Vector3(0,0,41)
		23,24:
			var edge=code==24
			var height=2.8 if edge else 1.55
			road.label="SIDE LEDGE" if edge else "DROP"
			road.add_deck(g,Vector3(0,0,45),6.,0.,12.,height)
			if edge: road.add_deck(g,Vector3(-2.,0,33),2.,0.,17.,height)
			g.tank.position=Vector3(0,0,41)
		25:
			road.label="CENTRE RIDGE"
			road.add_deck(g,Vector3(0,0,35),1.38,1.8,7.,.68)
			g.tank.position=Vector3(0,0,41)
		_:
			# Narrow wet patch on the north-west approach, clear of the test lane.
			if code==0: paint_strip(g,Rect2(-7.4,-29.96,2.35,6.))
			return
	g.kit.flush()
	g.terrain.sample(g)
	g.inertia.spring=g.terrain.plane
	g.tank_mesh.position.y=g.inertia.spring.y
	g.tank_mesh.rotation=Vector3(g.inertia.spring.x,0,g.inertia.spring.z)
	g.hull_col.position.y=g.common.hull_center_y+g.inertia.spring.y
	cam_y=g.inertia.spring.y

func paint_strip(g,rect:Rect2):
	patches.append([rect,g.common.wet_grip])
	if g.fork_mode:return # Wet edges are part of the Borough pavement shader.
	var m=StandardMaterial3D.new()
	m.albedo_texture=preload("res://assets/southwark/asphalt.png")
	m.normal_enabled=true
	# Only the separate grip test needs this source normal.
	m.normal_texture=load("res://assets/southwark/asphalt_normal.png")
	m.normal_scale=.35
	m.albedo_color=Color(.33,.44,.53,1.)
	if course==27:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color=Color(.47,.53,.58,.54)
		m.roughness=.23
	else: m.roughness=.11
	m.uv1_scale=Vector3(rect.size.x,rect.size.y,1.)*.36
	var plate=MeshInstance3D.new()
	plate.mesh=PlaneMesh.new()
	plate.mesh.size=rect.size
	plate.material_override=m
	g.add_child(plate)
	plate.position=Vector3(rect.get_center().x,.009,rect.get_center().y)

func mu(p:Vector3,dry:float)->float:
	for r in patches:
		if r[0].has_point(Vector2(p.x,p.z)): return r[1]
	if absf(p.x)>9.12 and absf(p.z)>7.12: return paving
	return dry

func reset():
	side_v=0.
	sliding=false
	bias=0.
	load_share=Vector2(.5,.5)
	slip=Vector2.ZERO
	contact=Vector2.ONE
	belly=0.
	active=false
	mode="GRIP"
	waiting=false

func evaluate(g,dt:float,brake:bool):
	if waiting: return
	var r=g.terrain
	var t=g.tank.transform
	var b=r.half_gauge
	var dry=g.common.track_grip if r.near_ground and r.plane.y>.0001 else g.common.asphalt_grip
	base_grip=dry
	grip=Vector2.ONE*dry
	paving=g.common.paving_grip
	if not patches.is_empty() or absf(t.origin.x)>5.:
		for i in 2:
			var p=t.origin+t.basis.x*(-b if i==0 else b)
			grip[i]=(mu(p,dry)*2.+mu(p+t.basis.z*1.42,dry)+mu(p-t.basis.z*1.42,dry))*.25
	active=brake or (r.near_ground and (r.plane.y>.0001 or absf(r.grade)>.0008)) or not grip.is_equal_approx(Vector2.ONE*dry) or absf(side_v)>.0001 or absf(bias)>.0001
	slip=Vector2.ZERO
	belly=0.
	load_share=Vector2(.5,.5)
	contact=Vector2.ONE
	mode="GRIP"
	if not active:
		sliding=false
		return
	var bank=r.plane.z
	var h=g.common.balance_height
	var centrifugal=g.speed*(g.inertia.yaw_rate+bias)
	lateral_g=-9.81*sin(bank)+centrifugal
	var normal=maxf(1.,9.81*cos(bank)*cos(r.grade))
	var offset=h*clampf(lateral_g/normal,-1.5,1.5)
	roll_margin=b+.5*r.width-absf(offset)
	var right=clampf(.5+.5*offset/b,0.,1.)
	load_share=Vector2(1.-right,right)
	if r.near_ground and r.plane.y>.0001:
		var heights=r.heights
		var center=r.plane.y
		var left_clear=center-b*tan(bank)-heights.x
		var right_clear=center+b*tan(bank)-heights.y
		# Track contact depends on the actual sprung pose as well as the
		# support plane. Vertical bounce unloads both sides.
		var pose=g.inertia.spring
		var flex=clampf(g.common.contact_travel,.06,.28)
		var gap=Vector2(left_clear,right_clear)
		# On a crest the contact point migrates away from the midpoint.
		# Use the same longitudinal support samples as the sprung pose.
		var pitch=tan(pose.x)
		var roll=tan(pose.z)
		var clearance=Vector2(INF,INF)
		# Do not carry a load across the unsupported edge of a vertical drop.
		for p in r.contacts:
			if not r.continuous_slope: break
			var index=0 if p.x<0. else 1
			clearance[index]=minf(clearance[index],pose.y+p.x*roll+p.z*pitch-p.y)
		for i in 2:
			var side=-b if i==0 else b
			var separation=clearance[i] if is_finite(clearance[i]) else pose.y+side*roll-heights[i]
			gap[i]=maxf(gap[i],minf(separation,flex*2.))
			contact[i]=1.-smoothstep(.045,flex,gap[i])
		if r.middle>.001:
			belly=smoothstep(.005,flex,r.middle-maxf(heights.x,heights.y))
		load_share*=contact
		if belly>0.:
			mode="BELLY"
			if belly>.96:
				side_v=0.
				bias=0.
		elif contact.x<.12 or contact.y<.12: mode="UNLOADED"
		# Only hand over where the surface physically ends. Test the hull
		# centre and flank, not a trigger attached to a demonstration course.
		var floor_mid=r.floor_at(t.origin)
		var left=r.floor_at(t.origin-t.basis.x*b)
		var right_y=r.floor_at(t.origin+t.basis.x*b)
		var low=minf(left,right_y)
		var high=maxf(left,right_y)
		var over_edge=pose.y-floor_mid>.88 and pose.y-low>.98
		var lateral=high-low>1.15 and high-floor_mid>.88 and absf(bank)>.23
		var fall_edge=maxf(r.floor_at(t.origin+t.basis.z*.54),r.floor_at(t.origin-t.basis.z*.54))
		var falling=fall_edge-high>.94 and pose.y-high>.97
		if over_edge and (falling or lateral or (roll_margin<0. and high-low>1.)):
			release(g)
			return
	# Lateral and forward impulses are resolved together after the current
	# drive and brake request is known. Never consume the preceding tick's drive force.

func resolve(g,v:float,next:float,gas:float,brake:bool,dt:float)->float:
	if not active: return next
	var mass=g.inertia.mass_kg
	var r=g.terrain
	var n=mass*9.81*cos(r.plane.z)*cos(r.grade)
	var caps=grip*load_share*n
	var request=g.inertia.drive_force
	var gravity=mass*9.81*sin(r.grade)
	if brake:
		# Maximal ground braking is limited by grip, including rolling loss.
		# Only aerodynamic drag may act in addition to the contact limit.
		var rolling=.0265*n if absf(v)>.0001 else 0.
		var limit=g.inertia.brake_effort+rolling
		request=clampf(gravity-mass*v/dt,-limit,limit)
	elif absf(r.grade)>.0008: request=r.last_force
	# Coulomb static equilibrium. At rest use only the impulse required to
	# cancel the transverse velocity, never a constant downhill acceleration.
	var lateral=side_v+lateral_g*dt
	var need=absf(lateral)*mass/dt
	var total=caps.x+caps.y
	if need<=total and absf(side_v)<.006:
		sliding=false
	elif need>total+.01:
		sliding=true
	if sliding:
		caps*=g.common.slide_ratio
		total=caps.x+caps.y
	# Reserve a share of each tread's friction circle for the lateral load.
	# Once sliding, the same bounded force opposes slip in both directions.
	var lateral_force=minf(need,total)
	if sliding and need>total:
		var combined=Vector2(request,need).length()
		lateral_force*=need/maxf(combined,.001)
	side_v=move_toward(lateral,0.,lateral_force*dt/mass)
	if absf(side_v)<.0001:
		side_v=0.
		sliding=false
	if absf(side_v)>.03: mode="SLIDE"
	var portion=lateral_force/maxf(total,.001)
	caps*=sqrt(maxf(0.,1.-portion*portion))
	var want=absf(request)*.5
	var force=Vector2(minf(want,caps.x),minf(want,caps.y))
	# A uniform surface can support unequal tread loads. Share unused
	# traction before registering wheelspin. Keep true split-grip yaw.
	var paired=not sliding and absf(grip.x-grip.y)<.0001 and minf(contact.x,contact.y)>.98 and belly<.001
	if paired:
		var spare=(caps-force).max(Vector2.ZERO)
		var reserve=spare.x+spare.y
		if reserve>.1:
			force+=spare*clampf((2.*want-force.x-force.y)/reserve,0.,1.)
	var missing=maxf(0.,2.*want-force.x-force.y)
	if brake:
		# Ideal grip-limited braking. Do not force a locked-track skid.
		r.last_force=signf(request)*(force.x+force.y)
		r.normal=n
		var free=v+(r.last_force-gravity)*dt/mass
		next=move_toward(free,0.,62.*v*v*dt/mass)
		if absf(next)<.00001: next=0.
		if mode=="GRIP":
			mode="HOLD" if next==0. else ("GRIP LIMIT" if missing>.1 else "BRAKE")
	elif missing>.1:
		# Limit only the portion of propulsion/braking already integrated.
		# Respect the speed governor, including on sign changes near rest.
		if absf(r.grade)<.0008:
			var drag=mass*.26+62.*v*v
			var avail=force.x+force.y
			var received=signf(request)*avail
			var candidate=move_toward(v+received*dt/mass,0.,drag*dt/mass)
			if gas==0. or v*gas<0.:
				next=signf(v)*maxf(0.,candidate*signf(v))
			else: next=candidate
		else:
			# Reintegrate from the actual force before rolling drag and the
			# speed limit. Subtracting from an already stopped speed can reverse it.
			var received=signf(request)*(force.x+force.y)
			var free=v+(received/mass-9.81*sin(r.grade))*dt
			var drag=.0265*9.81*cos(r.grade)+62.*v*v/mass
			if received*free<0.:
				drag=minf(drag,maxf(0.,caps.x+caps.y-absf(received))/mass)
			next=move_toward(free,0.,drag*dt)
		if gas!=0.:
			slip=(Vector2.ONE*want-force).max(Vector2.ZERO)/maxf(want,1.)
			if paired: slip=Vector2.ONE*missing/maxf(2.*want,1.)
			if mode=="GRIP": mode="TRACK SLIP"
	if belly>0.:
		next=move_toward(next,0.,belly*4.6*dt)
	if load_share.x+load_share.y<.05: g.inertia.yaw_rate=0.
	# Static transverse contact can balance braking torque on a uniform
	# cross slope. Retain differential yaw for split surfaces and lifted tracks.
	var torque=signf(request)*(force.y-force.x)*r.half_gauge
	if paired:
		torque=0.
	bias=clampf(bias+torque*dt/g.inertia.yaw_inertia,-.32,.32)
	bias*=exp(-dt*(3.6 if absf(torque)>1. else 6.))
	if absf(bias)<.0001: bias=0.
	next=clampf(next,-4.2,g.SPEED)
	g.inertia.accel=(next-v)/dt
	return next


func travel(side:float,gas:float,dt:float)->float:
	var i=0 if side>0. else 1
	return gas*slip[i]*dt*2.8

func release(g):
	var rb=RigidBody3D.new()
	rb.name="FreeChassis"
	rb.mass=g.inertia.mass_kg
	rb.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass=Vector3.UP*g.common.balance_height
	rb.collision_layer=1024
	rb.collision_mask=32|g.Shared.DRIVE|256
	rb.continuous_cd=true
	rb.contact_monitor=true
	rb.max_contacts_reported=12
	rb.physics_material_override=PhysicsMaterial.new()
	# Treads still rolling over a lip have little longitudinal resistance.
	# Restore sliding friction once they land or if the body rolls onto a side.
	rb.physics_material_override.friction=.085
	rb.physics_material_override.bounce=.025
	rb.angular_damp=.28
	for spec in [[Vector3(-1.407,.48,0),Vector3(.69,.96,4.45)],[Vector3(1.407,.48,0),Vector3(.69,.96,4.45)],[Vector3(0,1.18,0),Vector3(3.48,1.37,5.98)],[Vector3(0,2.23,.04),Vector3(2.24,1.05,2.42)]]:
		var col=CollisionShape3D.new()
		var shape:Shape3D
		if spec[0].x!=0.:
			shape=ConvexPolygonShape3D.new()
			var belt=PackedVector3Array()
			for x in [-.344,.344]:
				for j in g.terrain.stations.size(): belt.append(Vector3(x,g.terrain.clearance[j]-.48,-g.terrain.stations[j]))
				belt.append(Vector3(x,.56,-2.82))
				belt.append(Vector3(x,.56,2.80))
			shape.points=belt
		else:
			shape=BoxShape3D.new()
			shape.size=spec[1]
		col.shape=shape
		col.position=spec[0]
		rb.add_child(col)
	rb.transform=g.tank_mesh.global_transform
	rb.linear_velocity=-g.tank.basis.z*g.speed+g.tank.basis.x*side_v+Vector3.UP*minf(0.,g.inertia.rate.y)
	rb.angular_velocity=g.tank.basis*Vector3(g.inertia.rate.x,g.inertia.yaw_rate,g.inertia.rate.z)
	g.add_child(rb)
	rigid=rb
	release_height=rb.position.y
	last_vertical=rb.linear_velocity.y
	recovery=0.
	air_time=0.
	touchdown=false
	g.concrete.reset(g)
	g.concrete.proxy.collision_layer=0
	g.concrete.proxy.collision_mask=0
	g.tank.collision_layer=0
	g.speed=0.
	g.inertia.arrest()
	g.inertia.yaw_rate=0.
	g.signed_travel=0.
	load_share=Vector2.ZERO
	contact=Vector2.ZERO
	slip=Vector2.ZERO
	mode="FREE"

func follow(g,dt:float):
	var rb=rigid
	var at=rb.global_transform
	var up=at.basis.y.dot(Vector3.UP)
	var tilt=rad_to_deg(acos(clampf(up,-1.,1.)))
	peak_roll=maxf(peak_roll,tilt)
	var hit=rb.get_contact_count()>0
	var v=rb.linear_velocity
	if not hit: air_time+=dt
	if hit and (up<.77 or at.origin.y<.41):
		rb.physics_material_override.friction=.62
	var change=v.y-last_vertical
	if hit and change>1. and last_vertical<-.9 and (at.origin.y<.46 or tilt>50.):
		impact=maxf(impact,change)
		touchdown=true
	last_vertical=v.y
	if up<.33: tipped=true
	mode="ROLLED  /  R reset" if tipped else ("LANDING" if touchdown else ("AIR" if not hit else "FREE"))
	g.tank.position=Vector3(at.origin.x,0,at.origin.z)
	g.tank_mesh.global_transform=at
	g.measured=Vector2(v.x,v.z).length()
	g.terrain.plane.y=maxf(0.,(at*rb.center_of_mass).y-g.common.balance_height)
	if tipped: return
	# Restore control only once the chassis has landed upright and the
	# spring pose can safely take over. A rolled hull stays physical until reset.
	if hit and up>.97 and absf(v.y)<.38 and rb.angular_velocity.length()<.66 and at.origin.y<.16:
		recovery+=dt
	else: recovery=0.
	if recovery<.16: return
	g.tank.rotation.y=at.basis.get_euler().y
	g.tank.collision_layer=g.TANK
	g.concrete.proxy.collision_layer=g.concrete.CONTACT
	g.concrete.proxy.collision_mask=g.concrete.DIVIDER
	rb.collision_layer=0
	rb.collision_mask=0
	rb.queue_free()
	rigid=null
	g.reset_motion()
	g.speed=clampf(-v.dot(g.tank.basis.z),-4.2,g.SPEED)
	side_v=v.dot(g.tank.basis.x)
	mode="LANDED"
