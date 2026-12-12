extends TestCase


func _config() -> Dictionary:
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))
	return document["tanks"][0]["suspension"]


func _model() -> SuspensionModel:
	var rests := PackedVector3Array()
	for x: float in [-1.4, 1.4]:
		for station: int in 8:
			rests.append(Vector3(x, 0.49, -1.93 + station * 0.55))
	return SuspensionModel.new(_config(), rests)


func _flat(model: SuspensionModel, compression: float = 0.0) -> void:
	var config: Dictionary = _config()
	var distance: float = config["maximum_compression_m"] + config["wheel_radius_m"] + config["tread_contact_padding_m"] - compression
	for i: int in model.compressions.size():
		model.sample_wheel(i, distance)


func test_flat_static_and_airborne_are_level() -> void:
	var model: SuspensionModel = _model()
	_flat(model, 0.03)
	model.step(0.0, 0.0, 2.0)
	assert_true(model.angles.is_zero_approx())
	for i: int in model.compressions.size():
		model.sample_wheel(i, -1.0)
	model.step(0.0, 0.0, 2.0)
	assert_true(model.angles.is_zero_approx())
	assert_true(is_equal_approx(model.visual_heights[0], -_config()["maximum_droop_m"]))


func test_compression_limits_radius_and_oblique_correction() -> void:
	var model: SuspensionModel = _model()
	var config: Dictionary = _config()
	var radius: float = config["wheel_radius_m"] + config["tread_contact_padding_m"]
	assert_eq(model.compression_from_hit(-1.0), -config["maximum_droop_m"])
	assert_eq(model.compression_from_hit(0.0), config["maximum_compression_m"])
	assert_eq(model.compression_from_hit(100.0), -config["maximum_droop_m"])
	model.sample_wheel(0, 100.0)
	assert_true(not model.grounded[0], "ground beyond full droop does not support hull")
	assert_eq(model.compression_from_hit(0.0, 0.1), -config["maximum_droop_m"])
	assert_true(is_zero_approx(model.compression_from_hit(config["maximum_compression_m"] + radius)))
	assert_true(is_zero_approx(model.compression_from_hit(config["maximum_compression_m"] + radius / 0.5, 0.5)))
	assert_true(model.ray_length() >= config["maximum_compression_m"] + config["maximum_droop_m"] + radius)


func test_acceleration_braking_and_left_turn_signs() -> void:
	var model: SuspensionModel = _model()
	_flat(model)
	assert_true(model.target_angles(2.0, 0.0).x > 0.0, "acceleration raises -Z nose")
	assert_true(model.target_angles(-2.0, 0.0).x < 0.0, "braking lowers nose")
	assert_true(model.target_angles(0.0, -2.0).y < 0.0, "left turn lowers outside/right side")
	model.step(2.0, -2.0, 0.1)
	assert_true(model.angles.x > 0.0 and model.angles.y < 0.0)


func test_ground_slope_and_missing_support() -> void:
	var model: SuspensionModel = _model()
	_flat(model)
	for i: int in 16:
		model.compressions[i] = 0.1 if i % 8 < 4 else 0.0
	assert_true(model.ground_angles().x > 0.0, "front compression raises nose")
	assert_true(is_zero_approx(model.ground_angles().y))
	for i: int in 16:
		model.compressions[i] = 0.0 if i < 8 else 0.1
	assert_true(model.ground_angles().y > 0.0, "right ground raises right side")
	assert_true(is_zero_approx(model.ground_angles().x))
	for i: int in 8:
		model.sample_wheel(i, -1.0)
	assert_true(is_zero_approx(model.ground_angles().y), "missing side is not a fictitious slope")


func test_damped_settling_has_small_overshoot() -> void:
	var model: SuspensionModel = _model()
	var target: float = model.target_angles(2.0, 0.0).x
	var peak: float = 0.0
	for tick: int in 240:
		model.step(2.0, 0.0, 1.0 / 120.0)
		peak = maxf(peak, model.angles.x)
	assert_true(peak > target and peak < target * 1.03, "zeta .78 has under 3% overshoot")
	assert_true(absf(model.angles.x - target) < 0.00001)
	assert_true(absf(model.angular_velocity.x) < 0.00001)


func test_frame_subdivision_and_visual_response() -> void:
	var whole: SuspensionModel = _model()
	_flat(whole, 0.1)
	whole.recoil_kick()
	whole.step(2.0, -1.0, 1.0)
	for fps: int in [30, 60, 144]:
		var split: SuspensionModel = _model()
		_flat(split, 0.1)
		split.recoil_kick()
		for tick: int in fps:
			split.step(2.0, -1.0, 1.0 / fps)
		assert_true(whole.angles.distance_to(split.angles) < 0.000001, "angular position frame split")
		assert_true(whole.angular_velocity.distance_to(split.angular_velocity) < 0.000001, "angular velocity frame split")
		assert_true(absf(whole.visual_heights[0] - split.visual_heights[0]) < 0.000001)
	var model: SuspensionModel = _model()
	_flat(model, 0.1)
	model.step(0.0, 0.0, 1.0 / 24.0)
	assert_true(absf(model.visual_heights[0] - 0.1 * (1.0 - exp(-1.0))) < 0.000001)


func test_limits_cancel_outward_spin_and_allow_recovery() -> void:
	var model: SuspensionModel = _model()
	var config: Dictionary = _config()
	var limits := Vector2(deg_to_rad(config["max_pitch_deg"]), deg_to_rad(config["max_roll_deg"]))
	assert_true(model.target_angles(1000.0, -1000.0).is_equal_approx(Vector2(limits.x, -limits.y)))
	for tick: int in 120:
		model.recoil_kick()
		model.step(1000.0, -1000.0, 1.0 / 60.0)
		assert_true(absf(model.angles.x) <= limits.x and absf(model.angles.y) <= limits.y)
	model.angles = limits
	model.angular_velocity = Vector2.ONE
	model.configure(config)
	assert_eq(model.angular_velocity, Vector2.ZERO)
	model.step(0.0, 0.0, 0.1)
	assert_true(model.angles.x < limits.x and model.angles.y < limits.y)


func test_recoil_returns_and_nonpositive_delta_is_noop() -> void:
	var model: SuspensionModel = _model()
	model.recoil_kick()
	assert_true(is_equal_approx(model.angular_velocity.x, deg_to_rad(_config()["recoil_pitch_kick_dps"])))
	model.step(0.0, 0.0, 0.0)
	model.step(0.0, 0.0, -1.0)
	assert_eq(model.angles, Vector2.ZERO)
	model.step(0.0, 0.0, 0.1)
	assert_true(model.angles.x > 0.0)
	model.step(0.0, 0.0, 3.0)
	assert_true(model.angles.length() < 0.000001 and model.angular_velocity.length() < 0.000001)


func test_critical_overdamped_and_config_reload() -> void:
	for damping: float in [1.0, 1.8]:
		var model: SuspensionModel = _model()
		var config: Dictionary = _config()
		config["damping_ratio"] = damping
		model.configure(config)
		model.step(2.0, 0.0, 0.1)
		assert_true(model.angles.x > 0.0 and model.angles.x < model.target_angles(2.0, 0.0).x)
		var before: Vector2 = model.angles
		model.configure(config)
		assert_eq(model.angles, before, "reload preserves spring state")
		model.step(2.0, 0.0, 10.0)
		assert_true(model.angles.distance_to(model.target_angles(2.0, 0.0)) < 0.000001)
