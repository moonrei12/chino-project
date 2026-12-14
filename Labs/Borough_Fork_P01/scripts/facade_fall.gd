extends Node3D
# Shared card geometry. No per-particle nodes, physics or timers.
const LIFE=3.25
const CAP=3
var slots:Array[MultiMeshInstance3D]=[]
var ages=PackedFloat32Array()
var serial=0

func _ready():
	var quad=QuadMesh.new()
	var m=ShaderMaterial.new()
	m.shader=preload("res://scripts/facade_fall.gdshader")
	m.set_shader_parameter("field",preload("res://assets/borough/Variation.png"))
	quad.material=m
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=quad
	batch.instance_count=68
	batch.custom_aabb=AABB(Vector3(-5,-2,-2),Vector3(10,11,10))
	var rng=RandomNumberGenerator.new()
	rng.seed=45807
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		# Front plume, delayed cornice falls, ground veil.
		var phase=0. if i<21 else (1. if i<56 else 2.)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),phase))
	for i in CAP:
		var node=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		slots.append(node)
		ages.append(LIFE)
	set_process(false)

func start(f:Dictionary,bay:Dictionary,point:Vector3):
	var i=serial%CAP
	serial+=1
	var node=slots[i]
	var lateral=clampf((point-bay.at).dot(f.t),-f.span*.4,f.span*.4)
	node.global_transform=Transform3D(Basis(f.t,Vector3.UP,-f.n),bay.at)
	node.reset_physics_interpolation()
	node.set_instance_shader_parameter("strike",Vector3(lateral,clampf(point.y,.55,3.24),float(serial%97)))
	node.set_instance_shader_parameter("age",0.)
	node.show()
	ages[i]=0.
	set_process(true)

func _process(dt):
	var active=false
	for i in CAP:
		if ages[i]>=LIFE:continue
		ages[i]+=dt
		if ages[i]>=LIFE:
			slots[i].hide()
		else:
			active=true
			slots[i].set_instance_shader_parameter("age",ages[i])
	set_process(active)
