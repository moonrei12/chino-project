extends TestCase


func _hull() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))
	return data["tanks"][0]["hull"].duplicate(true)


func _close(actual: float, expected: float, message: String = "") -> void:
	assert_true(absf(actual - expected) < 0.000001, "%s: expected %s, got %s" % [message, expected, actual])


func test_acceleration_and_forward_limit() -> void:
	var hull: Dictionary = _hull()
	var model := TankDriveModel.new(hull)
	model.step(Vector2(0, 1), 0.5)
	_close(model.speed_mps, hull["accel_mps2"] * 0.5)
	model.step(Vector2(0, 1), 100.0)
	_close(model.speed_mps, hull["max_speed_mps"])
	model.step(Vector2(0, 2), 1.0)
	_close(model.speed_mps, hull["max_speed_mps"], "input clamped")


func test_reverse_speed_limit() -> void:
	var hull: Dictionary = _hull()
	var model := TankDriveModel.new(hull)
	model.step(Vector2(0, -1), 0.5)
	_close(model.speed_mps, -hull["accel_mps2"] * 0.5)
	model.step(Vector2(0, -1), 100.0)
	_close(model.speed_mps, -hull["reverse_speed_mps"])


func test_pivot_turn_and_angular_inertia() -> void:
	var hull: Dictionary = _hull()
	var model := TankDriveModel.new(hull)
	var ramp_time: float = deg_to_rad(hull["turn_rate_dps"]) / hull["yaw_accel"]
	model.step(Vector2(1, 0), ramp_time / 2.0)
	_close(model.speed_mps, 0.0)
	_close(model.angular_speed_rps, -deg_to_rad(hull["turn_rate_dps"]) / 2.0)
	model.step(Vector2(1, 0), ramp_time)
	_close(model.angular_speed_rps, -deg_to_rad(hull["turn_rate_dps"]))
	model.step(Vector2.ZERO, ramp_time / 2.0)
	_close(model.angular_speed_rps, -deg_to_rad(hull["turn_rate_dps"]) / 2.0)
	model.step(Vector2.ZERO, ramp_time)
	_close(model.angular_speed_rps, 0.0)
	model.step(Vector2(-1, 0), ramp_time)
	_close(model.angular_speed_rps, deg_to_rad(hull["turn_rate_dps"]))


func test_turn_rate_reduces_with_forward_and_reverse_speed() -> void:
	var hull: Dictionary = _hull()
	for direction: float in [1.0, -1.0]:
		var model := TankDriveModel.new(hull)
		model.step(Vector2(1, direction), 100.0)
		_close(model.angular_speed_rps, -deg_to_rad(hull["turn_rate_dps"]) * (1.0 - hull["moving_turn_reduction"]))
	hull["pivot_turn"] = false
	var no_pivot := TankDriveModel.new(hull)
	no_pivot.step(Vector2(1, 0), 1.0)
	_close(no_pivot.angular_speed_rps, 0.0)
	no_pivot.step(Vector2(1, 1), 1.0)
	assert_true(no_pivot.angular_speed_rps < 0.0, "non-pivot steering while moving")


func test_friction_stops_both_directions_without_reversing() -> void:
	var hull: Dictionary = _hull()
	for direction: float in [1.0, -1.0]:
		var model := TankDriveModel.new(hull)
		model.step(Vector2(0, direction), 1.0)
		var before: float = model.speed_mps
		model.step(Vector2.ZERO, 0.25)
		_close(model.speed_mps, before - direction * hull["friction_decel_mps2"] * 0.25)
		model.step(Vector2.ZERO, 100.0)
		_close(model.speed_mps, 0.0)


func test_opposite_input_brakes_then_uses_remaining_time() -> void:
	var hull: Dictionary = _hull()
	for direction: float in [1.0, -1.0]:
		var model := TankDriveModel.new(hull)
		model.step(Vector2(0, direction), 1.0)
		var before: float = model.speed_mps
		var stop_time: float = absf(before) / hull["brake_mps2"]
		model.step(Vector2(0, -direction), stop_time / 2.0)
		_close(model.speed_mps, before / 2.0, "brake rate, not friction or acceleration")
		model.step(Vector2(0, -direction), stop_time / 2.0 + 0.1)
		_close(model.speed_mps, -direction * hull["accel_mps2"] * 0.1, "time after crossing zero")


func test_frame_subdivision_consistency() -> void:
	# Compare one large step with 30/60/144 FPS and unequal subdivisions at
	# every phase boundary, not just after both models have reached their limits.
	var inputs: Array[Vector2] = [Vector2(1, 1), Vector2(-0.4, -1), Vector2.ZERO, Vector2(-1, -1), Vector2(0.3, 0.4), Vector2.ZERO]
	var durations: Array[float] = [0.13, 0.17, 0.07, 2.2, 0.63, 0.12]
	for fps: float in [30.0, 60.0, 144.0]:
		var whole := TankDriveModel.new(_hull())
		var split := TankDriveModel.new(_hull())
		for phase: int in inputs.size():
			whole.step(inputs[phase], durations[phase])
			var remaining: float = durations[phase]
			while remaining > 0.0:
				var dt: float = minf(remaining, 1.0 / fps)
				split.step(inputs[phase], dt)
				remaining -= dt
			_close(split.speed_mps, whole.speed_mps, "speed at %s FPS phase %s" % [fps, phase])
			_close(split.angular_speed_rps, whole.angular_speed_rps, "yaw at %s FPS phase %s" % [fps, phase])


func test_reload_preserves_motion_and_clamps_new_limits() -> void:
	var hull: Dictionary = _hull()
	var model := TankDriveModel.new(hull)
	model.step(Vector2(1, 1), 100.0)
	var speed: float = model.speed_mps
	var yaw: float = model.angular_speed_rps
	model.configure(hull)
	_close(model.speed_mps, speed)
	_close(model.angular_speed_rps, yaw)
	hull["max_speed_mps"] *= 0.5
	hull["turn_rate_dps"] *= 0.5
	model.configure(hull)
	_close(model.speed_mps, hull["max_speed_mps"])
	_close(model.angular_speed_rps, yaw * 0.5)
	hull["max_speed_mps"] = 999.0
	_close(model.speed_mps, speed * 0.5, "configuration copied")


func test_collision_feedback_removes_blocked_speed() -> void:
	var model := TankDriveModel.new(_hull())
	model.step(Vector2(0, 1), 1.0)
	var before: float = model.speed_mps
	model.limit_speed_to_motion(before * 2.0)
	_close(model.speed_mps, before)
	model.limit_speed_to_motion(before / 2.0)
	_close(model.speed_mps, before / 2.0)
	model.limit_speed_to_motion(-1.0)
	_close(model.speed_mps, 0.0)
	model.step(Vector2(0, -1), 1.0)
	model.limit_speed_to_motion(1.0)
	_close(model.speed_mps, 0.0)


func test_zero_delta_and_disabled_reverse_are_finite() -> void:
	var hull: Dictionary = _hull()
	hull["reverse_speed_mps"] = 0.0
	var model := TankDriveModel.new(hull)
	model.step(Vector2.ONE, 0.0)
	model.step(Vector2.ONE, -1.0)
	_close(model.speed_mps, 0.0)
	_close(model.angular_speed_rps, 0.0)
	model.step(Vector2(1, -1), 1.0)
	_close(model.speed_mps, 0.0)
	assert_true(is_finite(model.angular_speed_rps))
