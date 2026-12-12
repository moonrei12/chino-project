## TANK-007: node-free suspension geometry and angular spring response.
class_name SuspensionModel
extends RefCounted

## Godot -Z is forward: +pitch raises the nose, +roll lowers the left side.
var angles: Vector2 = Vector2.ZERO
var angular_velocity: Vector2 = Vector2.ZERO
var compressions: PackedFloat64Array = []
var visual_heights: PackedFloat64Array = []
var grounded: Array[bool] = []

var _config: Dictionary
var _rests: PackedVector3Array


func _init(config: Dictionary, wheel_rests: PackedVector3Array) -> void:
	_rests = wheel_rests.duplicate()
	compressions.resize(_rests.size())
	visual_heights.resize(_rests.size())
	grounded.resize(_rests.size())
	grounded.fill(false)
	configure(config)


func configure(config: Dictionary) -> void:
	_config = config.duplicate(true)
	for i: int in compressions.size():
		compressions[i] = _clamp_travel(compressions[i])
		visual_heights[i] = _clamp_travel(visual_heights[i])
	_limit_angles()


func ray_length() -> float:
	return _config["maximum_compression_m"] + _config["maximum_droop_m"] + _effective_radius() / _config["minimum_normal_alignment"]


## Negative distance means no hit. Ray radius is zero; preserve the original
## effective wheel radius / normal alignment correction for oblique ground.
func compression_from_hit(hit_distance: float, normal_alignment: float = 1.0) -> float:
	if hit_distance < 0.0 or normal_alignment < _config["minimum_normal_alignment"]:
		return -_config["maximum_droop_m"]
	return _clamp_travel(_config["maximum_compression_m"] - hit_distance + _effective_radius() / normal_alignment)


func sample_wheel(index: int, hit_distance: float, normal_alignment: float = 1.0) -> void:
	compressions[index] = compression_from_hit(hit_distance, normal_alignment)
	grounded[index] = hit_distance >= 0.0 and normal_alignment >= _config["minimum_normal_alignment"]
	if grounded[index]:
		var reachable: float = _config["maximum_compression_m"] + _config["maximum_droop_m"] + _effective_radius() / normal_alignment
		grounded[index] = hit_distance <= reachable


## Average compression and station position in front/rear and left/right groups.
## Unsupported groups cannot define a slope. Uniform compression gives zero tilt.
func ground_angles() -> Vector2:
	var center := Vector3.ZERO
	for rest: Vector3 in _rests:
		center += rest
	if _rests.is_empty():
		return Vector2.ZERO
	center /= _rests.size()
	var sums: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i: int in _rests.size():
		if not grounded[i]:
			continue
		var longitudinal: int = 0 if _rests[i].z < center.z else 1
		var lateral: int = 2 if _rests[i].x < center.x else 3
		sums[longitudinal] += Vector3(_rests[i].z, compressions[i], 1.0)
		sums[lateral] += Vector3(_rests[i].x, compressions[i], 1.0)
	var result := Vector2.ZERO
	if sums[0].z > 0.0 and sums[1].z > 0.0:
		var front: Vector3 = sums[0] / sums[0].z
		var rear: Vector3 = sums[1] / sums[1].z
		result.x = atan2(front.y - rear.y, rear.x - front.x)
	if sums[2].z > 0.0 and sums[3].z > 0.0:
		var left: Vector3 = sums[2] / sums[2].z
		var right: Vector3 = sums[3] / sums[3].z
		result.y = atan2(right.y - left.y, right.x - left.x)
	return result


## Forward acceleration raises the nose. Leftward acceleration (negative local X)
## makes the hull lean outward to the right (negative Godot Z rotation).
func target_angles(forward_accel: float, right_accel: float) -> Vector2:
	var target: Vector2 = ground_angles() + Vector2(
		deg_to_rad(forward_accel * _config["accel_pitch_deg_per_mps2"]),
		deg_to_rad(right_accel * _config["lateral_roll_deg_per_mps2"]))
	var limits: Vector2 = _angle_limits()
	return target.clamp(-limits, limits)


func recoil_kick() -> void:
	angular_velocity.x += deg_to_rad(_config["recoil_pitch_kick_dps"])
	_limit_angles()


func step(forward_accel: float, right_accel: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var blend: float = 1.0 - exp(-_config["visual_response"] * delta)
	for i: int in visual_heights.size():
		visual_heights[i] = lerpf(visual_heights[i], compressions[i], blend)
	var target: Vector2 = target_angles(forward_accel, right_accel)
	for axis: int in 2:
		var state: Vector2 = _spring(angles[axis] - target[axis], angular_velocity[axis], delta)
		angles[axis] = target[axis] + state.x
		angular_velocity[axis] = state.y
	_limit_angles()


## Exact constant-target solution of x'' + 2*zeta*omega*x' + omega^2*x = 0.
## Unity k=m*omega^2 and c=2*zeta*m*omega divided by sprung mass. No FPS tuning.
func _spring(displacement: float, speed: float, delta: float) -> Vector2:
	var omega: float = TAU * _config["frequency_hz"]
	var zeta: float = _config["damping_ratio"]
	var decay: float = omega * zeta
	if is_equal_approx(zeta, 1.0):
		var b: float = speed + omega * displacement
		var envelope: float = exp(-omega * delta)
		return Vector2(displacement + b * delta, speed - omega * b * delta) * envelope
	if zeta < 1.0:
		var frequency: float = omega * sqrt(1.0 - zeta * zeta)
		var sine: float = sin(frequency * delta)
		var cosine: float = cos(frequency * delta)
		var envelope: float = exp(-decay * delta)
		return Vector2(displacement * cosine + (speed + decay * displacement) * sine / frequency,
			speed * cosine - (decay * speed + omega * omega * displacement) * sine / frequency) * envelope
	var root: float = sqrt(zeta * zeta - 1.0)
	var slow: float = -omega / (zeta + root)
	var fast: float = -omega * (zeta + root)
	var a: float = (speed - fast * displacement) / (slow - fast)
	var b: float = displacement - a
	return Vector2(a * exp(slow * delta) + b * exp(fast * delta),
		slow * a * exp(slow * delta) + fast * b * exp(fast * delta))


func _effective_radius() -> float:
	return _config["wheel_radius_m"] + _config["tread_contact_padding_m"]


func _clamp_travel(value: float) -> float:
	return clampf(value, -_config["maximum_droop_m"], _config["maximum_compression_m"])


func _angle_limits() -> Vector2:
	return Vector2(deg_to_rad(_config["max_pitch_deg"]), deg_to_rad(_config["max_roll_deg"]))


func _limit_angles() -> void:
	var limits: Vector2 = _angle_limits()
	for axis: int in 2:
		angles[axis] = clampf(angles[axis], -limits[axis], limits[axis])
		# Cancel only outward spin; keep inward velocity so the hull can recover.
		if absf(angles[axis]) >= limits[axis] and angles[axis] * angular_velocity[axis] > 0.0:
			angular_velocity[axis] = 0.0
