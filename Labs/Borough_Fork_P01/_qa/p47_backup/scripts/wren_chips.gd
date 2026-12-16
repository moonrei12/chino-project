extends MultiMeshInstance3D
# Shared flying chips for Wren cars. No physics bodies or per-shard nodes.
const LIMIT=384
var clock:=0.
var last:=-10.
var index:=0
var glass_count:=0
var trim_count:=0
var dice=RandomNumberGenerator.new()

func _ready():
	dice.seed=83764
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface=ArrayMesh.new()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.48,0,-.21),Vector3(.23,0,-.54),Vector3(.52,.03,.03),Vector3(-.18,0,.56)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.use_colors=true
	multimesh.mesh=surface
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://scripts/wren_chips.gdshader")
	hide()

func advance(dt:float):
	if not visible:return
	clock+=dt
	if clock-last>2.25:
		hide()
		multimesh.visible_instance_count=0
		index=0
		clock=0.
	else:
		material_override.set_shader_parameter("age_clock",clock)

func spray(origin:Vector3,axis:Vector3,speed:float,glass:bool,ground:float):
	if not visible:
		show()
		material_override.set_shader_parameter("age_clock",clock)
		custom_aabb=AABB(origin-Vector3(12,4,12),Vector3(24,12,24))
	elif not custom_aabb.encloses(AABB(origin-Vector3(9,1,9),Vector3(18,6,18))):
		custom_aabb=custom_aabb.merge(AABB(origin-Vector3(12,4,12),Vector3(24,12,24)))
	last=clock
	var amount=26 if glass else 10
	if glass:glass_count+=amount
	else:trim_count+=amount
	var strength=clampf(.78+speed*.065,.84,1.4)
	var phase=dice.randf_range(0.,TAU)
	for j in amount:
		var angle=phase+TAU*(j+dice.randf_range(-.34,.34))/amount
		var side=Vector3(cos(angle),0.,sin(angle))
		var v=side*dice.randf_range(2.3,6.0) if glass else side*dice.randf_range(1.25,3.46)
		v+=axis*(.55 if glass else 1.26)
		v.y=dice.randf_range(1.26,4.35) if glass else dice.randf_range(.71,2.67)
		v*=strength
		var p=origin+side*.14
		var size=dice.randf_range(.036,.115) if glass else dice.randf_range(.089,.23)
		var shade=dice.randf()
		var shade_rgb=Color("8fbbc5").lerp(Color("d2e5e8"),shade) if glass else Color("151a20").lerp(Color("5c696c"),shade)
		if not glass and j%3==0:shade_rgb=Color("174865")
		shade_rgb=shade_rgb.srgb_to_linear()
		shade_rgb.a=(.75 if glass else .25)+clampf(ground,-.45,.45)*.5
		var scale3=Vector3(size*dice.randf_range(.34,.93),size,size*1.24)
		multimesh.set_instance_transform(index,Transform3D(Basis(Vector3.UP,angle)*Basis.from_scale(scale3),p))
		multimesh.set_instance_color(index,shade_rgb)
		multimesh.set_instance_custom_data(index,Color(v.x,v.y,v.z,clock))
		index=(index+1)%LIMIT
		multimesh.visible_instance_count=mini(LIMIT,multimesh.visible_instance_count+1)
