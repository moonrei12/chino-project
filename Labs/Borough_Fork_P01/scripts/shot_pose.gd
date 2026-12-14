extends RefCounted

# Gameplay animation curves, deliberately independent of contact and camera shake.
# Remove presentation offsets before each simulation tick. Only the short,
# swept floor displacement is authoritative for the controller and collider.
const SLIDE_END=.155
const FINISH=.49
const STROKE=.41
var slide:Node3D
var body:Node3D
var tower:Node3D
var slide_bind:Transform3D
var body_bind:Transform3D
var tower_bind:Transform3D
var active=false
var applied=false
var elapsed=0.
var amount=0.
var direction=Vector3.ZERO
var distance=0.
var amplitude=1.
var travel=0.
var lag=Vector3.ZERO
var fires=0
var stopped=false

func bind(g):
	slide=g.tip_node
	body=g.tank_mesh.find_child("Hull",true,false)
	tower=g.turret
	slide_bind=slide.transform
	body_bind=body.transform
	tower_bind=tower.transform

func strip():
	if not applied:return
	slide.transform=slide_bind
	body.transform=body_bind
	tower.transform=tower_bind
	applied=false

func reset():
	strip()
	active=false
	elapsed=0.
	amount=0.
	travel=0.
	stopped=false
	lag=Vector3.ZERO

func begin(g,axis:Vector3):
	strip()
	fires+=1
	active=true
	elapsed=0.
	travel=0.
	stopped=false
	direction=-axis.slide(Vector3.UP).normalized()
	amplitude=clampf(sqrt(g.inertia.BASE_KG/g.inertia.mass_kg),.68,1.32)
	var grip=maxf(.12,(g.balance.grip.x+g.balance.grip.y)*.5)
	var scale_grip=clampf(g.common.asphalt_grip/grip,.74,1.45)
	distance=.078*amplitude*scale_grip*(.55 if g._held(KEY_SPACE) else 1.)

func move_body(g,dt:float):
	lag=lag.lerp(Vector3.ZERO,1.-exp(-9.*dt))
	if lag.length_squared()<.00000001:lag=Vector3.ZERO
	if not active or stopped or travel>=distance-.000001:return
	if g.bench or g.life.disabled or g.balance.rigid or g.on_foot:
		stopped=true
		return
	var u=clampf(elapsed/SLIDE_END,0.,1.)
	var delta=maxf(0.,distance*(1.-pow(1.-u,2.6))-travel)
	if delta<.000001:return
	var shift=direction*delta
	var pose=g.tank.transform
	var target=pose.translated(shift)
	if g.tank.test_move(pose,shift) or not g.terrain.allowed(pose,target) or not g._clear(g.tank,g.hull_col,target):
		stopped=true
		return
	g.tank.transform=target
	if g.stop_normal.dot(shift)>0.:g.stop_normal=Vector3.ZERO
	travel+=delta
	lag+=shift

func animate(g,dt:float):
	if not active:return
	elapsed+=dt
	if elapsed>=FINISH:
		active=false
		amount=0.
		return
	var t=elapsed
	var kick=1.-pow(1.-minf(1.,t/.083),2.45)
	amount=STROKE*kick*(1.-smoothstep(.103,.465,t))
	slide.position=slide_bind.origin+slide_bind.basis.z*amount
	var local_dir=(g.tank_mesh.global_basis.inverse()*direction).slide(Vector3.UP).normalized()
	var axis=Vector3.UP.cross(local_dir)
	var lift=sin(PI*minf(1.,t/.32))*exp(-3.3*t)-.16*sin(PI*smoothstep(.255,FINISH,t))
	var pivot=Vector3.UP*.93
	var rot=Basis(axis,.031*lift*amplitude)
	var shift=local_dir*(.065*amplitude*kick*(1.-smoothstep(.085,.38,t)))
	var pose=Transform3D(rot,pivot-rot*pivot+shift)
	# Wheels and belts keep their terrain pose. Upper nodes share the same pivot.
	body_bind=body.transform
	tower_bind=tower.transform
	body.transform=pose*body_bind
	tower.transform=pose*tower_bind
	applied=true
