extends RefCounted
# Each cloud lives in world space. Only age and exposure need updates.
const CLOUD=preload("res://scripts/airburst.gdshader")
var pool=[]
var sequence=0
var residue=preload("res://scripts/residue.gd").new()
# Impact selection is independent of launch calls and road geometry.
var effect_rng:=RandomNumberGenerator.new()
var impact_count:=0
var billow:=false

# Reuse faceted chip meshes without changing the motion or the shared pool.
var chips:Array[ArrayMesh]=[]

func build_chips():
	var rng=RandomNumberGenerator.new()
	rng.seed=7405
	for i in 6:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rim=PackedVector3Array()
		for j in 5:
			var theta=TAU*(j+rng.randf_range(-.19,.19))/5.
			rim.append(Vector3(cos(theta)*rng.randf_range(.28,.59),rng.randf_range(-.052,.045),sin(theta)*rng.randf_range(.18,.37)))
		var peak=Vector3(rng.randf_range(-.13,.14),rng.randf_range(.11,.27),.04)
		var bottom=Vector3(-.081,-rng.randf_range(.07,.19),-.045)
		for j in 5:
			var a=rim[j]
			var b=rim[(j+1)%5]
			for v in [peak,a,b,bottom,b,a]:st.add_vertex(v)
		st.generate_normals()
		chips.append(st.commit())

func dress_chips(pieces,first:int):
	for j in range(first,pieces.size()):
		var f=pieces[j]
		f.base_mesh=f.node.mesh
		f.node.mesh=chips[(sequence+j)%chips.size()]
		f.node.rotation=Vector3(j*1.38,j*.47,j*2.67)

func setup(g):
	effect_rng.randomize()
	build_chips()
	residue.setup(g,chips[0])
	var mesh=QuadMesh.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=176
	for i in batch.instance_count:batch.set_instance_transform(i,Transform3D.IDENTITY)
	batch.custom_aabb=AABB(Vector3(-17,-7,-17),Vector3(34,28,34))
	var columns=MultiMesh.new()
	columns.transform_format=MultiMesh.TRANSFORM_3D
	columns.mesh=mesh
	columns.instance_count=360
	columns.custom_aabb=batch.custom_aabb
	for i in columns.instance_count:columns.set_instance_transform(i,Transform3D.IDENTITY)
	var launch_batch=MultiMesh.new()
	launch_batch.mesh=mesh
	launch_batch.transform_format=MultiMesh.TRANSFORM_3D
	launch_batch.custom_aabb=batch.custom_aabb
	launch_batch.instance_count=144
	for i in launch_batch.instance_count:launch_batch.set_instance_transform(i,Transform3D.IDENTITY)
	var plane=PlaneMesh.new()
	plane.size=Vector2(12.,12.)
	for i in 12:
		var node=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.material_override=ShaderMaterial.new()
		node.material_override.shader=CLOUD
		node.hide()
		g.add_child(node)
		var ring=MeshInstance3D.new()
		ring.mesh=plane
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		ring.material_override=ShaderMaterial.new()
		ring.material_override.shader=preload("res://scripts/pressure.gdshader")
		ring.material_override.render_priority=-12
		ring.hide()
		g.add_child(ring)
		pool.append({"columns":columns,"impact_mesh":batch,"launch_mesh":launch_batch,"node":node,"ring":ring,"age":0.,"life":0.})

func update(g,f):
	f.ring.visible=f.age<f.ring_life
	if f.ring.visible:
		f.ring.material_override.set_shader_parameter("age",f.age)
		f.ring.material_override.set_shader_parameter("sky",.25 if g.night else 1.)
	var mat=f.node.material_override
	mat.set_shader_parameter("age",f.age)
	mat.set_shader_parameter("gain",g.common.gain(g.night)*g.common.flame_gain)

func emit_at(g,pos:Vector3,heading:Vector3,impact:bool):
	var shop=g.get_node_or_null("Apex")
	if shop:shop.window_gust(pos,g.blast.OUTER if impact else g.bits.GUST_RANGE,impact)
	var best=pool[0]
	for f in pool:
		if not f.node.visible:
			best=f
			break
		if f.age>best.age:best=f
	sequence+=1
	best.age=0.
	best.life=3.75 if impact else 2.88
	best.ring_life=.38 if impact else .235
	best.ring.material_override.set_shader_parameter("impact",impact)
	best.node.global_position=pos
	best.ring.global_position=Vector3(pos.x,.109,pos.z)
	var mat=best.node.material_override
	if not impact:
		residue.begin()
		mat.set_shader_parameter("body_at",g.tank_mesh.global_position)
		mat.set_shader_parameter("body_frame",g.tank_mesh.global_basis.orthonormalized())
		var grip=(g.balance.grip.x+g.balance.grip.y)*.5
		mat.set_shader_parameter("dryness",smoothstep(g.common.wet_grip,g.common.asphalt_grip,grip) if g.common.asphalt_grip>g.common.wet_grip else 1.)
	mat.set_shader_parameter("heading",heading)
	if impact:
		if impact_count%2==0:billow=effect_rng.randi_range(0,1)==1
		else:billow=not billow
		impact_count+=1
	best.node.multimesh=(best.columns if billow else best.impact_mesh) if impact else best.launch_mesh
	mat.set_shader_parameter("billow",impact and billow)
	mat.set_shader_parameter("impact",impact)
	mat.set_shader_parameter("seed",float(sequence%991))
	update(g,best)
	best.node.show()

func step(g,dt):
	for f in pool:
		if not f.node.visible:continue
		f.age+=dt
		if f.age>=f.life:
			f.node.hide()
			f.ring.hide()
		else:update(g,f)

func clear():
	residue.clear()
	for f in pool:
		f.node.hide()
		f.ring.hide()
