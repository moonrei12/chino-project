@tool
extends RefCounted
## A batch is local to one independently removable prop or architectural section.
const SURFACES := preload("res://assets/southwark/surfaces.png")
const SHOPS := preload("res://assets/southwark/frontages.png")
const FINISH := preload("res://systems/southwark/surfaces.gdshader")
var paints: Dictionary = {}
var batches: Dictionary = {}
var unit := BoxMesh.new()
var tube := CylinderMesh.new()
var globe := SphereMesh.new()
var panel := QuadMesh.new()
var font := SystemFont.new()

func _init() -> void:
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 12
	globe.radial_segments = 12
	globe.rings = 7
	panel.size = Vector2.ONE
	font.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	font.font_weight = 700
	for spec: Array in [["stone",0,4.1,"b0b6bb",0.67],["roof",1,5.3,"b4b7bc",0.63],["brick",2,3.2,"d6cec4",0.87],["cement",3,4.0,"bebbb4",0.77]]:
		var mat := ShaderMaterial.new()
		mat.shader = FINISH
		mat.set_shader_parameter("atlas", SURFACES)
		mat.set_shader_parameter("relief", preload("res://assets/southwark/surfaces_normal.png"))
		mat.set_shader_parameter("packed_orm", preload("res://assets/southwark/surfaces_orm.png"))
		mat.set_shader_parameter("corner", Vector2(spec[1] % 2, int(spec[1] / 2)) * 0.5)
		mat.set_shader_parameter("scale_m", spec[2])
		mat.set_shader_parameter("tint", Color(spec[3]))
		mat.set_shader_parameter("reflectivity", spec[4])
		paints[spec[0]] = mat
	for i: int in 4:
		var m := ShaderMaterial.new()
		m.shader = FINISH
		m.set_shader_parameter("frontage",true)
		m.set_shader_parameter("atlas",SHOPS)
		m.set_shader_parameter("relief", preload("res://assets/southwark/frontages_normal.png"))
		m.set_shader_parameter("packed_orm", preload("res://assets/southwark/frontages_orm.png"))
		m.set_shader_parameter("corner",Vector2(i%2, i >> 1)*.5)
		paints["shop%d" % i] = m
	var cover := ShaderMaterial.new()
	cover.shader = preload("res://systems/southwark/iron.gdshader")
	cover.set_shader_parameter("relief",preload("res://assets/southwark/iron_normal.png"))
	cover.set_shader_parameter("packed_orm",preload("res://assets/southwark/iron_orm.png"))
	paints["iron"] = cover
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://systems/southwark/glazing.gdshader")
	glass.set_shader_parameter("elevation",SHOPS)
	paints["glass"] = glass
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://systems/southwark/contact.gdshader")
	paints["contact"] = contact
	for i: int in 4:
		var skin := StandardMaterial3D.new()
		skin.albedo_texture = preload("res://assets/southwark/bus.png")
		skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		skin.uv1_scale = Vector3(.99,.243,1.)
		skin.uv1_offset = Vector3(.005,i*.25+.0035,0.)
		skin.roughness = .44 if i%2==0 else .236
		skin.metallic = .29 if i%2==0 else .19
		paints["bus%d"%i]=skin

func root(parent: Node, title: String, at: Vector3, yaw: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	n.rotation.y = yaw
	parent.add_child(n)
	return n

func body(parent: Node, title: String, at: Vector3, size: Vector3, yaw: float = 0.0, offset: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = title
	b.position = at
	b.rotation.y = yaw
	parent.add_child(b)
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	c.position = offset
	b.add_child(c)
	return b

func paint(key: String) -> Material:
	if paints.has(key):
		return paints[key]
	var m := StandardMaterial3D.new()
	var colour := Color(key.right(6))
	m.albedo_color = colour
	m.roughness = .7
	if key.begins_with("!"):
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = 4.1
	elif key.begins_with("~"):
		m.metallic = .54
		m.roughness = .245
		m.clearcoat_enabled = true
		m.clearcoat = .52
		m.clearcoat_roughness = .18
	elif key.begins_with("+"):
		m.roughness = .35
		m.metallic = .31
	paints[key] = m
	return m

func part(parent: Node3D, shape: Mesh, pos: Vector3, size: Vector3, key: String, rot: Vector3 = Vector3.ZERO) -> void:
	var batch: Dictionary = batches.get_or_add(parent,{})
	var textured := paints.get(key) is ShaderMaterial or key.begins_with("shop") or key.begins_with("bus")
	var kind := "lit" if key.begins_with("!") else ("gloss" if key.begins_with("~") else ("satin" if key.begins_with("+") else "flat"))
	var id := str(shape.get_instance_id()) + (key if textured else kind)
	var data: Array = batch.get_or_add(id, [shape, key, textured, [], []])
	data[3].append(Transform3D(Basis.from_euler(rot).scaled_local(size),pos))
	if not textured:
		data[4].append(Color(key.right(6)))

func box(parent: Node3D, pos: Vector3, size: Vector3, key: String, rot: Vector3 = Vector3.ZERO) -> void:
	part(parent,unit,pos,size,key,rot)

func cyl(parent: Node3D, pos: Vector3, radius: float, length: float, key: String, rot: Vector3 = Vector3.ZERO) -> void:
	part(parent,tube,pos,Vector3(radius*2,length,radius*2),key,rot)

func flush() -> void:
	for parent: Node3D in batches:
		for data: Array in batches[parent].values():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = not data[2]
			mm.mesh = data[0]
			mm.instance_count = data[3].size()
			for i: int in mm.instance_count:
				mm.set_instance_transform(i,data[3][i])
				if mm.use_colors:
					mm.set_instance_color(i,data[4][i])
			var model := MultiMeshInstance3D.new()
			model.multimesh = mm
			if mm.use_colors:
				var key: String = data[1]
				var mode: String = key[0] if key[0] in ["!", "~", "+"] else ""
				var surface: StandardMaterial3D = paint(mode+"ffffff")
				surface.vertex_color_use_as_albedo = true
				surface.vertex_color_is_srgb = true
				if mode == "!":
					surface.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				model.material_override = surface
			else:
				model.material_override = paint(data[1])
			if data[1] in ["contact","iron"]:
				model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			model.visibility_range_end = 112. if parent.name.begins_with("Skyline") else 96.
			model.name = "Details"
			parent.add_child(model)
	batches.clear()

func label(parent: Node3D, txt: String, p: Vector3, height: float, color: String, rot: Vector3 = Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = font
	l.font_size = 88
	l.pixel_size = height / 72.0
	l.modulate = Color(color)
	l.outline_size = 0
	l.position = p
	l.rotation = rot
	l.double_sided = false
	l.shaded = true
	l.no_depth_test = false
	l.visibility_range_end = 56
	parent.add_child(l)
	return l

func lamp(parent: Node3D, p: Vector3, col: String, power: float, radius: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(col)
	l.light_energy = power
	l.omni_range = radius
	l.omni_attenuation = 1.32
	l.shadow_enabled = shadow
	l.distance_fade_enabled = true
	l.distance_fade_begin = 35
	l.distance_fade_length = 19
	l.distance_fade_shadow = 27
	parent.add_child(l)
	return l
