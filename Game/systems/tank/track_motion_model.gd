## TANK-008/009: measured belt speeds -> signed belt distance -> visual phase.
class_name TrackMotionModel
extends RefCounted

enum BeltSide { LEFT, RIGHT }

var _config: Dictionary
# GDScript floats are doubles. Do not store cumulative travel in Vector2 (float32).
var _left_distance_m: float = 0.0
var _right_distance_m: float = 0.0


func _init(config: Dictionary) -> void:
	configure(config)


## Validated running_gear data; reloading preserves accumulated travel.
func configure(config: Dictionary) -> void:
	_config = config.duplicate(true)


func step(forward_speed_mps: float, yaw_rate_rps: float, delta: float) -> void:
	if delta <= 0.0:
		return
	# Godot: forward = -Z, positive yaw turns left. The left belt is inside.
	var differential: float = yaw_rate_rps * _config["track_width_m"] / 2.0
	step_tracks(forward_speed_mps - differential, forward_speed_mps + differential, delta)


func step_tracks(left_mps: float, right_mps: float, delta: float) -> void:
	if delta > 0.0:
		_left_distance_m += left_mps * delta
		_right_distance_m += right_mps * delta


func distance_m(side: BeltSide) -> float:
	return _left_distance_m if side == BeltSide.LEFT else _right_distance_m


## Wrapped radians about the wheels' parent-space +X axis.
func wheel_angle(side: BeltSide, radius: float) -> float:
	return fposmod(_config["wheel_rotation_sign"] * distance_m(side) / radius, TAU)


## Wrap in double precision before converting to a material's float32 Vector3.
func uv_offset(side: BeltSide) -> Vector3:
	var phase: float = fposmod(distance_m(side) * _config["track_uv_per_m"] * _config["track_uv_sign"], 1.0)
	return Vector3(phase, 0.0, 0.0) if _config["track_uv_axis"] == "u" else Vector3(0.0, phase, 0.0)
