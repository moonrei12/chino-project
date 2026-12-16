extends RefCounted
# Tunable game motion at a fixed physics tick. SI units, radians.
var accel:=0.0
var yaw_rate:=0.0
var pan_rate:=0.0
var load_factor:=0.0
var spring:=Vector3.ZERO
var rate:=Vector3.ZERO

# Fictional balance values for the player controller; not vehicle specifications.
const BASE_KG=50000.
var mass_kg:float=BASE_KG
var yaw_inertia:float
var drive_force:=0.
var brake_effort:=0.
var impact_impulse:=0.
var impact_count:=0
var load_shift:=Vector2.ZERO

func _init(kg:float=BASE_KG):
	mass_kg=kg
	yaw_inertia=mass_kg*4.15

# Passive drivetrain resistance, distinct from service braking.
func lift_off(v:float,limit:float)->float:
	return limit*lerpf(.84,1.,smoothstep(.2,3.,absf(v)))

func advance(v:float, limit:float, gas:float, steer:float, dt:float, road_mu:float=.50,release_force:float=124000.)->float:
	var reversing=gas*v<0.
	brake_effort=0.
	var stopping=reversing or gas==0.
	var cap=4.2 if v<0. or (v==0. and gas<0.) else limit
	var ratio=clampf(absf(v)/cap,0.,1.)
	var normal_load=mass_kg*9.81
	var drag=normal_load*(.26/9.81)+62.*v*v
	# Slew drive effort, not the velocity. Friction is bounded by the current load.
	var request=signf(gas)*((102000. if gas>0. else 80500.)-23500.*ratio*ratio)
	if stopping:
		request=-signf(v)*(196000. if reversing else lift_off(v,release_force))
	drive_force=move_toward(drive_force,request,dt*(780000. if stopping else 139000.))
	if stopping and drive_force*v>0.: drive_force=0.
	var traction=normal_load*road_mu
	var push=clampf(drive_force,-traction,traction)
	var friction=signf(v)*drag if v!=0. else signf(push)*minf(absf(push),drag)
	var next=v+(push-friction)*dt/mass_kg
	if stopping and v*next<=0.:
		next=0.
		drive_force=0.
	# Respect a rolling start supplied by the scene even before drive effort builds.
	if not stopping and absf(v)>=cap and absf(drive_force)<drag:
		drive_force=signf(v)*drag
		next=v
	next=clampf(next,-4.2,limit)
	accel=(next-v)/dt
	load_factor=lerpf(load_factor,0. if stopping else minf(1.,absf(drive_force)/82000.),1.-exp(-dt*4.))
	update_yaw(v,steer,false,dt)
	return next

func apply_brake(v:float,dt:float,settings):
	# Independent of the direction selector. Keep static holding pressure at rest.
	drive_force=0.
	brake_effort=settings.brake_force if absf(v)<.0001 else move_toward(brake_effort,settings.brake_force,settings.brake_rate*dt)
	load_factor=lerpf(load_factor,0.,1.-exp(-dt*4.))
	update_yaw(v,0.,true,dt)

func update_yaw(v:float,steer:float,brake:bool,dt:float):
	var desired=0. if brake else steer*lerpf(.48,.295,smoothstep(1.2,10.,absf(v)))
	var slowing=desired*yaw_rate<0. or absf(desired)<absf(yaw_rate)
	var torque=194000. if slowing else 125000.
	if brake: torque=250000.
	yaw_rate=move_toward(yaw_rate,desired,torque*dt/yaw_inertia)

func arrest():
	accel=0.
	drive_force=0.

func obstacle_contact(before:float,after:float,normal_fraction:float):
	if absf(before-after)<.1: return
	impact_impulse=mass_kg*(after-before)*clampf(normal_fraction,0.,1.)
	impact_count+=1
	# Brief pitch response only. The contact plane and camera never rebound.
	rate.x+=clampf(impact_impulse/BASE_KG*.132,-1.45,1.45)

func facade_speed(v:float)->float:
	# One bounded energy cost per facade contact, never applied to free props.
	var energy=.5*mass_kg*v*v
	var loss=minf(energy*.74,BASE_KG*minf(24.,.24*v*v))
	return signf(v)*sqrt(maxf(0.,2.*(energy-loss)/mass_kg))

# Animation acceleration limit with stopping distance and shortest arc.
func pan(angle:float,goal:float,dt:float)->float:
	var err=angle_difference(angle,goal)
	if absf(err)<0.0007 and absf(pan_rate)<.024:
		pan_rate=0.0
		return angle
	var stopping=sqrt(2.0*.94*absf(err))
	var requested=signf(err)*minf(.41,stopping)
	var slowing=pan_rate*err<0.0 or absf(requested)<absf(pan_rate)
	pan_rate=move_toward(pan_rate,requested,(1.02 if slowing else .76)*dt)
	var step=pan_rate*dt
	if signf(step)==signf(err) and absf(step)>=absf(err) and absf(pan_rate)<.06:
		pan_rate=0.0
		return goal
	return angle+step

# Semi-implicit angular and vertical integration. Contact pushes up;
# downward acceleration is bounded by gravity, independent of camera.
func settle(contact:Vector3,forward_accel:float,lateral_accel:float,dt:float):
	var goal=contact
	var free=1.-smoothstep(.015,.25,contact.y)
	# Longitudinal and lateral load transfer drive the two body springs.
	var ratio=mass_kg/BASE_KG
	load_shift=Vector2(forward_accel,lateral_accel)*mass_kg
	goal.x+=clampf(load_shift.x/BASE_KG*.012,-.055,.04)*free
	goal.z-=clampf(load_shift.y/BASE_KG*.009,-.035,.035)*free
	var hz=Vector3(11.,17.,11.)/sqrt(ratio)
	var force=(goal-spring)*hz*hz-rate*hz*Vector3(1.52,1.58,1.6)
	force.y=maxf(-9.81,force.y)
	rate+=force*dt
	spring+=rate*dt
	# Compression travel is finite. A landing dissipates the vertical impulse.
	# Keep the lowest corner near pavement even on diagonal contact.
	var clearance=2.36*absf(sin(spring.x))+1.34*absf(sin(spring.z))
	var stop=maxf(maxf(0.,goal.y-.115),clearance-.026)
	if contact.y<0.:stop=contact.y-.025
	if spring.y<stop:
		spring.y=stop
		rate.y=maxf(0.,rate.y)
	if spring.length_squared()<1e-10 and rate.length_squared()<1e-9:
		spring=Vector3.ZERO
		rate=Vector3.ZERO
