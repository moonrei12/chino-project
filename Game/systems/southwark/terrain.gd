@tool
extends Node3D
## Square road chunks share their edge samples. Only touched chunks rebuild their Jolt shape.
const ROAD_SHADER := preload("res://systems/southwark/road.gdshader")
const ASPHALT := preload("res://assets/southwark/asphalt.png")
var chunks: Dictionary = {}
var settings: Dictionary
var material: ShaderMaterial
var side: int
var cells: int
var half: int
var impacts := 0
var decals: Array[Decal] = []

func build(config: Dictionary) -> void:
	settings = config
	side = int(config.tile_m)
	cells = int(config.subdivisions)
	half = int(config.half_size_m)
	material = ShaderMaterial.new()
	material.shader = ROAD_SHADER
	material.set_shader_parameter("tar", ASPHALT)
	material.set_shader_parameter("road_normal",preload("res://assets/southwark/asphalt_normal.png"))
	material.set_shader_parameter("road_orm",preload("res://assets/southwark/asphalt_orm.png"))
	var tile := PlaneMesh.new()
	tile.size = Vector2(side, side)
	tile.material = material
	var shape := BoxShape3D.new()
	shape.size = Vector3(side, 1, side)
	for x: int in range(-half, half, side):
		for z: int in range(-half, half, side):
			var body := StaticBody3D.new()
			body.name = "Road_%s_%s" % [x, z]
			body.position = Vector3(x + side * 0.5, 0, z + side * 0.5)
			add_child(body)
			var surface := MeshInstance3D.new()
			surface.mesh = tile
			surface.layers = 3
			surface.name = "Surface"
			body.add_child(surface)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position.y = -0.5
			collider.name = "Bed"
			body.add_child(collider)
			chunks[Vector2i(x, z)] = body
	# Continue the streets past the playable perimeter so the zoomed-out view has no sky gaps.
	for i: int in 4:
		var edge := MeshInstance3D.new()
		var ground := PlaneMesh.new()
		ground.size = Vector2(half*3,half)
		ground.material = material
		edge.mesh = ground
		edge.rotation.y = i*PI*.5
		edge.position = edge.basis*Vector3(half*.5,0,half*1.5)
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(edge)
	for p: Array in config.damaged_road_m:
		dent(Vector3(p[0],0,p[1]))
	impacts = 0

func dent(hit: Vector3) -> void:
	var radius: float = settings.crater_radius_m
	for k: Vector2i in chunks:
		var origin := Vector2(k)
		var location := Vector2(hit.x, hit.z) - origin
		if location.distance_to(location.clamp(Vector2.ZERO, Vector2.ONE * side)) >= radius:
			continue
		_deform(chunks[k], location, radius)
	impacts += 1
	if DisplayServer.get_name()=="headless":return
	var centre := Vector3(hit.x,-.14,hit.z)
	for mark: Decal in decals:
		if mark.position.distance_squared_to(centre) < .6:return
	while decals.size()>=int(settings.decal_limit):
		decals.pop_front().queue_free()
	var decal := Decal.new()
	decal.texture_albedo = preload("res://assets/southwark/break.png")
	decal.cull_mask = 2
	decal.size = Vector3(radius*2.18,1.8,radius*2.15)
	decal.position = centre
	decal.rotation.y = fposmod(hit.x*.73+hit.z*.357,TAU)
	decal.modulate = Color(.84,.86,.89,1.)
	decal.upper_fade=.14
	decal.lower_fade=.13
	add_child(decal)
	decals.append(decal)

func _deform(body: StaticBody3D, hit: Vector2, radius: float) -> void:
	var surface: MeshInstance3D = body.get_node("Surface")
	var bed: CollisionShape3D = body.get_node("Bed")
	if surface.mesh is PlaneMesh:
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(side, side)
		sheet.subdivide_width = cells - 1
		sheet.subdivide_depth = cells - 1
		surface.mesh = sheet
	var arrays := surface.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in verts.size():
		var p := Vector2(verts[i].x, verts[i].z) + Vector2.ONE * side * 0.5
		var world := body.position + verts[i]
		var variation := sin(world.x * 8.4 + world.z * 6.6) * cos(world.z * 9.1) * 0.07
		var r := p.distance_to(hit) / radius * (1.+variation*1.2)
		if r < 1.0:
			var bowl := 1.0 - smoothstep(0.08, 0.97, r)
			var rim := smoothstep(0.63, 0.84, r) * (1.0 - smoothstep(0.84, 1.0, r))
			var depth: float = -settings.crater_depth_m * bowl + 0.118 * rim + variation * (1.0 - r*.7)
			verts[i].y = minf(verts[i].y, depth) if verts[i].y < 0.0 else depth
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in verts:
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)
	for i: int in index:
		st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	st.set_material(material)
	surface.mesh = st.commit()
	bed.position.y = 0.0
	bed.shape = surface.mesh.create_trimesh_shape()
