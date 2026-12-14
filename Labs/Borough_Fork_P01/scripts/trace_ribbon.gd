extends Node3D
# Detached visual only. Each short stroke follows its own frozen world path.
const LIFE:=.185
var pool:Array[MeshInstance3D]=[]
var paths:Array[Dictionary]=[]
var next:=0
var emitted:=0

func _ready():
	var quad=QuadMesh.new()
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 4:
		var m=MeshInstance3D.new()
		m.mesh=quad
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override=ShaderMaterial.new()
		m.material_override.shader=preload("res://scripts/spark_tail.gdshader")
		m.extra_cull_margin=2.
		m.hide()
		add_child(m)
		pool.append(m)
		paths.append({})

func clear():
	for i in pool.size():
		pool[i].hide()
		paths[i]={}

func emit(port:Node3D,dest:Vector3):
	var start=port.global_position
	var dir=-port.global_basis.z.normalized()
	var distance=(dest-start).dot(dir)
	if distance<.28:return
	var end=start+dir*distance
	var i=next
	next=(next+1)%pool.size()
	emitted+=1
	paths[i]={"start":start,"end":end,"t":0.,"life":clampf(distance*.005,.065,LIFE)}
	_project(i)

func _project(i):
	var p=paths[i]
	var u:float=p.t/p.life
	var tip:Vector3=p.start.lerp(p.end,u)
	var delta:Vector3=tip-p.start
	var length:float=minf(delta.length(),minf(1.32,p.start.distance_to(p.end)*.18))
	var axis:=delta.normalized()*length
	var m=pool[i]
	m.visible=length>.04
	m.global_position=tip-axis*.5
	m.material_override.set_shader_parameter("stroke",axis)
	m.material_override.set_shader_parameter("intensity",1.-smoothstep(.77,1.,u))

func _process(dt):
	for i in paths.size():
		var p=paths[i]
		if p.is_empty():continue
		p.t+=dt
		if p.t>=p.life:
			pool[i].hide()
			paths[i]={}
		else:_project(i)
