## VFX-001. Add under the model root. All its meshes share one private overlay.
class_name Contaminable
extends Node

const OVERLAY: Shader = preload("res://systems/vfx/contamination_overlay.gdshader")

@export var target_id: String
var state: ContaminationState
var _material: ShaderMaterial
var _previous: Dictionary = {}
var _visible: bool = false


func _ready() -> void:
	set_process(false)
	if not DataDB.is_loaded():
		push_error("Contaminable: missing contamination data")
		return
	state = ContaminationState.new(DataDB.get_record("cont_settings_default"), DataDB.get_records("contaminants"))
	if not Contamination.register_target(target_id, state):
		push_error("Contaminable: missing or duplicate target_id " + target_id)
		return
	_material = ShaderMaterial.new()
	_material.shader = OVERLAY
	_bind_meshes(get_parent() as Node3D)
	_set_palette()
	_update_material()
	state.changed.connect(_update_material)
	state.wetness_changed.connect(_update_wetness)
	DataDB.data_reloaded.connect(_reload_config)


func _exit_tree() -> void:
	if _material != null:
		Contamination.unregister_target(target_id, state)
		DataDB.data_reloaded.disconnect(_reload_config)
		state.changed.disconnect(_update_material)
		state.wetness_changed.disconnect(_update_wetness)
		_set_visible(false)
		_previous.clear()
		_material = null
	request_ready()


func _process(delta: float) -> void:
	if GameState.state() == GameStateMachine.State.RUN:
		state.advance(delta)


func _reload_config() -> void:
	state.configure(DataDB.get_record("cont_settings_default"), DataDB.get_records("contaminants"))
	_set_palette()


func _bind_meshes(root: Node3D) -> void:
	var bounds := AABB()
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	var inverse: Transform3D = root.global_transform.affine_inverse()
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		# Bind pose unifies all pieces while keeping dirt attached as parts move.
		var local: Transform3D = inverse * mesh.global_transform
		var box: AABB = local * mesh.get_aabb()
		bounds = box if _previous.is_empty() else bounds.merge(box)
		_previous[mesh] = mesh.material_overlay
		var rows: Basis = local.basis.transposed()
		for i: int in 3:
			var row: Vector3 = rows[i]
			mesh.set_instance_shader_parameter("root_row_%d" % i, Vector4(row.x, row.y, row.z, local.origin[i]))
	_material.set_shader_parameter("height_range", Vector2(bounds.position.y, maxf(bounds.size.y, 0.0001)))
	# Root faces -Z. Use the rear overhang to estimate hull length without the forward projection.
	_material.set_shader_parameter("tank_extent", Vector2(bounds.size.x * 0.5, bounds.end.z).maxf(0.0001))


func _set_palette() -> void:
	var dry := PackedVector4Array()
	var wet := PackedVector4Array()
	var specular := PackedVector2Array()
	for kind: String in ContaminationState.KINDS:
		var spec: Dictionary = state.kinds[kind]
		dry.append(_finish(spec["dry"]))
		wet.append(_finish(spec["wet"]))
		specular.append(Vector2(spec["dry"]["specular"], spec["wet"]["specular"]))
	_material.set_shader_parameter("dry_finish", dry)
	_material.set_shader_parameter("wet_finish", wet)
	_material.set_shader_parameter("reflection", specular)
	var params: Dictionary = state.surface_params(target_id)
	for key: String in params:
		_material.set_shader_parameter(key, params[key])


func _finish(spec: Dictionary) -> Vector4:
	var tint: Color = Color.html(spec["color"]).srgb_to_linear()
	return Vector4(tint.r, tint.g, tint.b, spec["roughness"])


# A clean model needs neither the transparent draw calls nor a screen texture copy.
func _set_visible(enabled: bool) -> void:
	if _visible == enabled:
		return
	_visible = enabled
	for mesh: MeshInstance3D in _previous:
		if not is_instance_valid(mesh):
			continue
		if enabled:
			_previous[mesh] = mesh.material_overlay
			mesh.material_overlay = _material
		elif mesh.material_overlay == _material:
			mesh.material_overlay = _previous[mesh]


func _update_material() -> void:
	set_process(state.is_drying())
	_set_visible(not state.is_clean())
	if not _visible:
		return
	var params: Dictionary = state.to_shader_params()
	for key: String in params:
		_material.set_shader_parameter(key, params[key])


func _update_wetness() -> void:
	set_process(state.is_drying())
	_material.set_shader_parameter("layers", state.layer_params())
