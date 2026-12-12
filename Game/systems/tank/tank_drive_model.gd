## TANK-001: signed longitudinal speed and steering inertia, independent of nodes.
class_name TankDriveModel
extends RefCounted

## Positive speed is hull-local -Z; negative yaw turns right around world +Y.
var speed_mps: float = 0.0:
	get:
		return _speed_mps
var angular_speed_rps: float = 0.0:
	get:
		return _steering_rate_rps * _turn_factor()

var _hull: Dictionary
var _speed_mps: float = 0.0
var _steering_rate_rps: float = 0.0


func _init(hull: Dictionary) -> void:
	configure(hull)


## Validated DataDB hull data. Reload preserves motion within the new limits.
func configure(hull: Dictionary) -> void:
	_hull = hull.duplicate(true)
	_speed_mps = clampf(_speed_mps, -_hull["reverse_speed_mps"], _hull["max_speed_mps"])
	var limit: float = deg_to_rad(_hull["turn_rate_dps"])
	_steering_rate_rps = clampf(_steering_rate_rps, -limit, limit)


func step(movement: Vector2, delta: float) -> void:
	if delta <= 0.0:
		return
	var throttle: float = clampf(movement.y, -1.0, 1.0)
	var remaining: float = delta
	if is_zero_approx(throttle):
		_speed_mps = move_toward(_speed_mps, 0.0, _hull["friction_decel_mps2"] * delta)
	else:
		# Split exactly at zero so a long frame brakes, then accelerates in reverse.
		if _speed_mps * throttle < 0.0:
			var braking_time: float = minf(remaining, absf(_speed_mps) / _hull["brake_mps2"])
			_speed_mps = move_toward(_speed_mps, 0.0, _hull["brake_mps2"] * braking_time)
			remaining -= braking_time
		var limit: float = _hull["max_speed_mps"] if throttle > 0.0 else _hull["reverse_speed_mps"]
		var target: float = throttle * limit
		var rate: float = _hull["accel_mps2"] if absf(target) >= absf(_speed_mps) else _hull["brake_mps2"]
		_speed_mps = move_toward(_speed_mps, target, rate * remaining)
	# Slew the unattenuated steering rate, then apply the speed-dependent ratio.
	# Keeping these independent makes simultaneous acceleration/turning invariant
	# under frame subdivision (for unchanged input), including release and reversal.
	var target_yaw: float = -clampf(movement.x, -1.0, 1.0) * deg_to_rad(_hull["turn_rate_dps"])
	_steering_rate_rps = move_toward(_steering_rate_rps, target_yaw, _hull["yaw_accel"] * delta)


## Physics feedback can remove blocked motion, but cannot add speed or reverse it.
func limit_speed_to_motion(actual_speed_mps: float) -> void:
	_speed_mps = clampf(actual_speed_mps, minf(0.0, _speed_mps), maxf(0.0, _speed_mps))


func _turn_factor() -> float:
	var limit: float = _hull["max_speed_mps"] if _speed_mps >= 0.0 else _hull["reverse_speed_mps"]
	var fraction: float = clampf(absf(_speed_mps) / limit, 0.0, 1.0) if limit > 0.0 else 0.0
	var factor: float = 1.0 - _hull["moving_turn_reduction"] * fraction
	# Non-pivot vehicles lose steering continuously as they approach rest.
	return factor if _hull["pivot_turn"] else factor * fraction
