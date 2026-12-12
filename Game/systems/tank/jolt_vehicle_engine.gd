## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
class_name JoltVehicleEngine
extends RefCounted

const RPM_PER_RAD_S: float = 60.0 / TAU

var rpm: float
var _settings: Dictionary


func _init(settings: Dictionary) -> void:
	configure(settings)


func configure(settings: Dictionary) -> void:
	_settings = settings
	set_rpm(rpm)


## LinearCurve clamps outside its knots. DataSchema requires increasing x.
static func sample_curve(points: Array, x: float) -> float:
	if x <= points[0][0]:
		return points[0][1]
	for index: int in range(1, points.size()):
		var right: Array = points[index]
		if x <= right[0]:
			var left: Array = points[index - 1]
			return lerpf(left[1], right[1], inverse_lerp(left[0], right[0], x))
	return points.back()[1]


func set_rpm(value: float) -> void:
	rpm = clampf(value, _settings["min_rpm"], _settings["max_rpm"])


func torque(throttle: float) -> float:
	var normalized: float = rpm / _settings["max_rpm"]
	return clampf(throttle, 0.0, 1.0) * _settings["max_torque_nm"] * sample_curve(_settings["torque_curve"], normalized)


func free_run(throttle: float, delta: float) -> void:
	set_rpm(rpm * maxf(0.0, 1.0 - _settings["angular_damping"] * delta))
	set_rpm(rpm + RPM_PER_RAD_S * torque(throttle) * delta / _settings["inertia_kg_m2"])
