extends Node3D
# Dynamic vertical suspension travel. Jolt integrates the vertical axis.
# The existing character controller owns horizontal translation and heading.
const Ground=32
const Gear=64
class VerticalContact extends RigidBody3D:
	var base:Vector3
	var goal:Vector3
	var yaw:=0.
	var travel:=0.
	var offset:=0.
	var grounded:=false
	var on_car:=false
	var touched:=false
	var contacts:=0
	var height:=0.
	var support_y:=0.
	var rebase:=true
	func _integrate_forces(state:PhysicsDirectBodyState3D):
		var x=state.transform
		var v=state.linear_velocity
		if rebase or Vector2(goal.x-x.origin.x,goal.z-x.origin.z).length_squared()>1.:
			x.origin=goal
			v=Vector3.ZERO
			rebase=false
		x.basis=Basis(Vector3.UP,yaw)
		x.origin.x=goal.x
		x.origin.z=goal.z
		var dy=x.origin.y-goal.y
		x.origin.y=goal.y+clampf(dy,-.075,.14)
		v.y=clampf(v.y+(-26.-380.*dy-19.*v.y)*state.step,-4.,4.)
		if dy<-.075: v.y=maxf(v.y,0.)
		if dy>.14: v.y=minf(v.y,0.)
		state.transform=x
		state.linear_velocity=Vector3(0,v.y,0)
		state.angular_velocity=Vector3.ZERO
		on_car=false
		grounded=false
		for j in state.get_contact_count():
			var obj=state.get_contact_collider_object(j)
			if obj and obj.has_meta("panel_vehicle"):
				on_car=true
				touched=true
				contacts+=1
			if state.get_contact_local_normal(j).y>.4: grounded=true
		height=x.origin.y-offset
		travel=clampf(height,-.075,1.85)

var wheels:Array[VerticalContact]=[]
var pads:Array[VerticalContact]=[]
var bodies:Array[VerticalContact]=[]

func setup(g):
	# Road blocks own layer 32 so the floor can deform locally.
	for w in g.wheels:
		if not w[3]: continue
		var cylinder=CylinderShape3D.new()
		cylinder.height=.46
		cylinder.radius=.39
		var body=make(g,w[2],cylinder,.39)
		body.get_child(0).rotation.z=PI*.5
		wheels.append(body)
	for side in [-1.,1.]:
		for j in 11:
			var box=BoxShape3D.new()
			box.size=Vector3(.68,.10,.505)
			pads.append(make(g,Vector3(1.38*side,0.,(j-5)*.52),box,.05))
	align(g,true)

func make(g,base:Vector3,shape:Shape3D,offset:float)->VerticalContact:
	var b=VerticalContact.new()
	b.name=("Wheel_" if offset>.2 else "Pad_")+str(bodies.size())
	b.offset=offset
	b.base=Vector3(base.x,0,base.z)
	b.mass=90. if offset>.2 else 28.
	b.can_sleep=false
	b.custom_integrator=true
	b.lock_rotation=true
	b.collision_layer=Gear
	b.collision_mask=Ground|g.Shared.WORLD
	b.max_contacts_reported=4
	var col=CollisionShape3D.new()
	col.shape=shape
	b.add_child(col)
	b.position=g.tank.to_global(b.base)+Vector3.UP*offset
	b.goal=b.position
	add_child(b)
	bodies.append(b)
	return b

func align(g,reset:bool=false):
	# Immutable for this pass. The visual stance consumes exactly the same
	# pad samples below, before any body or terrain can move again.
	var frame:Transform3D=g.tank.transform
	var yaw:float=g.tank.rotation.y
	g._prepare_support()
	for b in bodies:
		var p:=frame.origin+frame.basis.z*b.base.z+frame.basis.x*b.base.x
		b.support_y=g._support_height(p,false,true)
		b.goal=p+Vector3.UP*(b.offset+b.support_y)
		b.yaw=yaw
		if reset:
			b.rebase=true
			b.travel=0.
			b.on_car=false
			b.grounded=false

func pad_response(index:int,profile:float)->float:
	var b=pads[index]
	if not b.on_car: return profile
	return maxf(0.,profile+clampf(b.travel-profile,-.045,.045)*.5)

func wheel_response(index:int,profile:float)->float:
	var b=wheels[index]
	if not b.on_car: return profile
	return maxf(0.,profile+clampf(b.travel-profile,-.06,.06)*.75)
