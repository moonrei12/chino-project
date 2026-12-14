extends MultiMeshInstance3D
# A world-space batch shared by both outlets. Only live puffs are submitted.
const OUTLETS=[Vector3(-.406,1.795,3.047),Vector3(.406,1.795,3.047)]
const LIMIT=80
var live=0
var elapsed=0.
var owed=[.3,.7]
var previous=Transform3D.IDENTITY
var have_pose=false
var enabled=true
var rising=0.
var intensity=0.
var prev_load=0.
var last_side=[0,0]
var seed_rng=RandomNumberGenerator.new()
var pos=PackedVector3Array()
var velocity=PackedVector3Array()
var state=PackedColorArray()

func _ready():
	name="RearVapour"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	seed_rng.seed=18839
	pos.resize(LIMIT)
	velocity.resize(LIMIT)
	state.resize(LIMIT)
	var m=ShaderMaterial.new()
	m.shader=preload("res://scripts/rear_vapour.gdshader")
	m.set_shader_parameter("field",preload("res://assets/borough/Variation.png"))
	var quad=QuadMesh.new()
	quad.material=m
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=quad
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	extra_cull_margin=2.4

func clear_trail():
	live=0
	have_pose=false
	multimesh.visible_instance_count=0
	intensity=0.
	rising=0.
	prev_load=0.

func emit_pair(pose:Transform3D,dt:float,revs:float):
	var inherited=(pose.origin-previous.origin)/dt
	for i in 2:
		var pulse=.5+.5*sin(elapsed*(11.+revs*9.)+float(i)*2.7)
		owed[i]+=dt*(9.+13.*intensity+2.6*pulse)
		while owed[i]>=1. and live<LIMIT:
			owed[i]-=1.
			var j=live
			live+=1
			last_side[i]+=1
			var seed=seed_rng.randf()
			pos[j]=pose*(OUTLETS[i]+Vector3((seed-.5)*.065,0.,seed_rng.randf_range(-.034,.034)))
			var jet=Vector3((i-.5)*.16+(seed-.5)*.22,1.13+.42*pulse+.65*intensity,.23+.25*intensity)
			velocity[j]=pose.basis*jet+inherited*.38
			state[j]=Color(0.,seed,clampf(intensity+.12*(pulse-.5),0.,1.),.85+.35*seed+.26*intensity)

func _process(dt):
	if dt<=0.:return
	var g=get_parent()
	if not enabled or not g.tank_mesh.is_visible_in_tree() or (g.camera and g.camera.global_position.distance_squared_to(g.tank.global_position)>6400.):
		if have_pose:clear_trail()
		return
	var pose:Transform3D=g.tank_mesh.get_global_transform_interpolated()
	if not have_pose or previous.origin.distance_squared_to(pose.origin)>9. or dt>.25:
		clear_trail()
		previous=pose
		have_pose=true
	dt=minf(dt,.08)
	elapsed+=dt
	var power=clampf(g.inertia.load_factor,0.,1.)
	var revs=clampf(g.motors.revs,0.,1.)
	rising=clampf(rising*exp(-dt*2.55)+maxf(0.,power-prev_load)*1.72,0.,1.)
	prev_load=power
	var target=clampf(revs*.33+power*.39+rising*.68,0.,1.)
	intensity=lerpf(intensity,target,1.-exp(-dt*(9. if target>intensity else 3.)))
	if not g.life.disabled:emit_pair(pose,dt,revs)
	previous=pose
	var i=0
	while i<live:
		var data=state[i]
		data.r+=dt/data.a
		if data.r>=1.:
			live-=1
			state[i]=state[live]
			pos[i]=pos[live]
			velocity[i]=velocity[live]
			continue
		state[i]=data
		var t=data.r
		var drift=Vector3(.35+.2*sin(2.*elapsed+data.g*6.),.42+.16*data.g,.16+.23*cos(data.g*4.+elapsed))
		velocity[i]=velocity[i].lerp(drift,1.-exp(-dt*(1.13+t*1.35)))
		pos[i]+=velocity[i]*dt
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos[i]))
		multimesh.set_instance_custom_data(i,data)
		i+=1
	multimesh.visible_instance_count=live
