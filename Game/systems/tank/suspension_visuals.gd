## TANK-007: probes use the upright collision frame, independent of cosmetic tilt.
## Owns only Model pitch/roll and wheel position.y; TANK-008 owns wheel spin.
extends Node

var _body: CharacterBody3D
var _visual: Node3D
var _model: SuspensionModel
var _config: Dictionary
var _wheels: Array[Node3D] = []
var _rest_y: PackedFloat64Array = []
var _probe_rests: PackedVector3Array = []
var _rest_rotation: Vector3
var _previous_velocity: Vector3


func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	_visual = _body.get_node("Model") as Node3D
	_rest_rotation = _visual.rotation
	_previous_velocity = _body.velocity
	# Run after TankController.move_and_slide(), including collision feedback.
	process_physics_priority = _body.process_physics_priority + 1
	DataDB.data_reloaded.connect(_reload_config)
	_reload_config()
	_connect_weapons.call_deferred()


func _reload_config() -> void:
	var record: Dictionary = DataDB.get_record(_body.tank_id)
	if record.is_empty():
		set_physics_process(false)
		return
	_config = record["suspension"]
	if _model == null or _wheels.size() != int(_config["wheels_per_side"]) * 2:
		# Restore only heights before re-discovering rests on a configuration change.
		for i: int in _wheels.size():
			_wheels[i].position.y = _rest_y[i]
		_visual.rotation.x = _rest_rotation.x
		_visual.rotation.z = _rest_rotation.z
		_wheels.clear()
		_rest_y.clear()
		_probe_rests.clear()
		for side: String in ["L", "R"]:
			for station: int in int(_config["wheels_per_side"]):
				var wheel := _visual.get_node_or_null("Tiger/Hull2/Wheel_%s_%02d" % [side, station + 1]) as Node3D
				if wheel == null:
					push_error("SuspensionVisuals: missing wheel %s %d" % [side, station + 1])
					set_physics_process(false)
					return
				_wheels.append(wheel)
				_rest_y.append(wheel.position.y)
				_probe_rests.append(_body.to_local(wheel.global_position))
		_model = SuspensionModel.new(_config, _probe_rests)
	else:
		_model.configure(_config)
	set_physics_process(true)


func _connect_weapons() -> void:
	var weapons: Node = _body.get_node_or_null("Weapons")
	if weapons != null and weapons.has_signal("main_fired"):
		# TANK-003 main_fired has no arguments. Do not use unbind(0).
		if not weapons.is_connected("main_fired", _on_main_fired):
			weapons.connect("main_fired", _on_main_fired)


func _on_main_fired() -> void:
	if _model != null:
		_model.recoil_kick()


func _physics_process(delta: float) -> void:
	if _model == null or delta <= 0.0:
		return
	var up: Vector3 = _body.global_basis.y.normalized()
	var space: PhysicsDirectSpaceState3D = _body.get_world_3d().direct_space_state
	var slope_limit: float = cos(deg_to_rad(_config["maximum_ground_angle_deg"]))
	for i: int in _probe_rests.size():
		# Do not use wheel.global_position: it already contains spring motion and
		# visual hull tilt, which would feed cosmetic motion back into the probes.
		var origin: Vector3 = _body.to_global(_probe_rests[i]) + up * _config["maximum_compression_m"]
		var query := PhysicsRayQueryParameters3D.create(origin, origin - up * _model.ray_length(), _body.collision_mask, [_body.get_rid()])
		var hit: Dictionary = space.intersect_ray(query)
		var distance: float = -1.0
		var alignment: float = 1.0
		if not hit.is_empty():
			var normal: Vector3 = hit["normal"]
			alignment = up.dot(normal)
			if normal.dot(Vector3.UP) >= slope_limit:
				distance = origin.distance_to(hit["position"])
		_model.sample_wheel(i, distance, alignment)
	var acceleration: Vector3 = (_body.velocity - _previous_velocity) / delta
	_previous_velocity = _body.velocity
	_model.step(acceleration.dot(-_body.global_basis.z), acceleration.dot(_body.global_basis.x), delta)
	_visual.rotation.x = _rest_rotation.x + _model.angles.x
	_visual.rotation.z = _rest_rotation.z + _model.angles.y
	for i: int in _wheels.size():
		_wheels[i].position.y = _rest_y[i] + _model.visual_heights[i]
