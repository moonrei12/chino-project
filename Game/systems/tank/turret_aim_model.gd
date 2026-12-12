## TANK-002: Godot forward -Z; positive elevation raises the barrel (+X rotation).
class_name TurretAimModel
extends RefCounted

var yaw_deg: float = 0.0
var elevation_deg: float = 0.0
var desired_yaw_deg: float = 0.0
var desired_elevation_deg: float = 0.0
var yaw_speed_dps: float = 0.0
var aim_error_deg: float = 0.0
var _config: Dictionary


func _init(config: Dictionary) -> void:
	configure(config)


func configure(config: Dictionary) -> void:
	_config = config.duplicate(true)
	elevation_deg = clampf(elevation_deg, _config["elevation_min"], _config["elevation_max"])


static func wrap_degrees(angle: float) -> float:
	return wrapf(angle, -180.0, 180.0)


static func target_yaw(direction_in_parent: Vector3) -> float:
	return rad_to_deg(atan2(-direction_in_parent.x, -direction_in_parent.z))


static func target_elevation(direction_in_turret: Vector3) -> float:
	return rad_to_deg(atan2(direction_in_turret.y, Vector2(direction_in_turret.x, direction_in_turret.z).length()))


## Split steps let the adapter transform the elevation target AFTER applying yaw.
func step_yaw(direction_in_parent: Vector3, delta: float) -> void:
	yaw_speed_dps = 0.0
	if delta <= 0.0 or Vector2(direction_in_parent.x, direction_in_parent.z).is_zero_approx():
		return
	desired_yaw_deg = target_yaw(direction_in_parent)
	var error: float = wrap_degrees(desired_yaw_deg - yaw_deg)
	var travel: float = clampf(error, -_config["turn_rate_dps"] * delta, _config["turn_rate_dps"] * delta)
	yaw_deg = wrap_degrees(yaw_deg + travel)
	yaw_speed_dps = travel / delta
	_update_error()


func step_elevation(direction_in_turret: Vector3, delta: float) -> void:
	if delta <= 0.0 or direction_in_turret.is_zero_approx():
		return
	desired_elevation_deg = target_elevation(direction_in_turret)
	var target: float = clampf(desired_elevation_deg, _config["elevation_min"], _config["elevation_max"])
	elevation_deg = move_toward(elevation_deg, target, _config["elevation_rate_dps"] * delta)
	_update_error()


func _update_error() -> void:
	# Preserve unreachable elevation error for the future HUD.
	aim_error_deg = maxf(absf(wrap_degrees(desired_yaw_deg - yaw_deg)), absf(desired_elevation_deg - elevation_deg))
