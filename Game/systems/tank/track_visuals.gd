## TANK-008: visual-only adapter for the imported Tiger running gear.
extends Node

var _model: TrackMotionModel
var _config: Dictionary
var _wheels: Array[Dictionary] = []
var _tracks: Array[Dictionary] = []

@onready var _tank: TankController = get_parent() as TankController


func _ready() -> void:
	var model_root: Node = _tank.get_node("Model")
	var stations: int = int(DataDB.get_record(_tank.tank_id)["suspension"]["wheels_per_side"])
	for side: TrackMotionModel.BeltSide in [TrackMotionModel.BeltSide.LEFT, TrackMotionModel.BeltSide.RIGHT]:
		var suffix: String = "L" if side == TrackMotionModel.BeltSide.LEFT else "R"
		for index: int in range(1, stations + 1):
			_cache_wheel(model_root, "Wheel_%s_%02d" % [suffix, index], side, "roadwheel_radius_m")
		_cache_wheel(model_root, "Sprocket_" + suffix, side, "sprocket_radius_m")
		_cache_wheel(model_root, "Idler_" + suffix, side, "idler_radius_m")
		var track: MeshInstance3D = model_root.find_child("Track_" + suffix, true, false) as MeshInstance3D
		for surface: int in track.mesh.get_surface_count():
			# Duplicate per surface, side AND tank. Keep the imported mesh/material intact.
			var material: BaseMaterial3D = track.get_active_material(surface).duplicate() as BaseMaterial3D
			track.set_surface_override_material(surface, material)
			_tracks.append({"material": material, "rest_offset": material.uv1_offset, "side": side})
	DataDB.data_reloaded.connect(_reload_config)
	_reload_config()
	_tank.tracks_sampled.connect(_on_tracks_sampled)


func _cache_wheel(root: Node, name_in_model: String, side: TrackMotionModel.BeltSide, radius_key: String) -> void:
	var wheel: Node3D = root.find_child(name_in_model, true, false) as Node3D
	_wheels.append({"node": wheel, "rest_basis": wheel.basis, "side": side, "radius_key": radius_key})


func _reload_config() -> void:
	var record: Dictionary = DataDB.get_record(_tank.tank_id)
	if record.is_empty():
		push_error("TrackVisuals: missing tank data " + _tank.tank_id)
		return
	_config = record["running_gear"]
	if _model == null:
		_model = TrackMotionModel.new(_config)
	else:
		_model.configure(_config)
	_apply_pose()


func _on_tracks_sampled(left_mps: float, right_mps: float, delta: float) -> void:
	if _model == null:
		return
	_model.step_tracks(left_mps, right_mps, delta)
	_apply_pose()


func _apply_pose() -> void:
	for wheel: Dictionary in _wheels:
		var angle: float = _model.wheel_angle(wheel["side"], _config[wheel["radius_key"]])
		var node: Node3D = wheel["node"]
		# Rebuild from rest, leaving each mesh's authored pivot/position unchanged.
		node.basis = Basis(Vector3.RIGHT, angle) * wheel["rest_basis"]
	for track: Dictionary in _tracks:
		var material: BaseMaterial3D = track["material"]
		material.uv1_offset = track["rest_offset"] + _model.uv_offset(track["side"])
