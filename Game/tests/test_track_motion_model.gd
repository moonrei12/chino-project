extends TestCase


func _config() -> Dictionary:
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))
	return document["tanks"][0]["running_gear"]


func _close(actual: float, expected: float) -> void:
	assert_true(absf(actual - expected) < 0.00000001, "%s != %s" % [actual, expected])


func test_forward_reverse_and_rest() -> void:
	var model := TrackMotionModel.new(_config())
	model.step(3.0, 0.0, 2.0)
	for side: TrackMotionModel.BeltSide in [TrackMotionModel.BeltSide.LEFT, TrackMotionModel.BeltSide.RIGHT]:
		_close(model.distance_m(side), 6.0)
	model.step(-4.0, 0.0, 2.0)
	model.step(0.0, 0.0, 100.0)
	for side: TrackMotionModel.BeltSide in [TrackMotionModel.BeltSide.LEFT, TrackMotionModel.BeltSide.RIGHT]:
		_close(model.distance_m(side), -2.0)


func test_pivots_in_both_directions_follow_godot_yaw() -> void:
	var config: Dictionary = _config()
	for yaw: float in [-0.5, 0.5]:
		var model := TrackMotionModel.new(config)
		model.step(0.0, yaw, 2.0)
		_close(model.distance_m(TrackMotionModel.BeltSide.LEFT), -yaw * config["track_width_m"])
		_close(model.distance_m(TrackMotionModel.BeltSide.RIGHT), yaw * config["track_width_m"])


func test_moving_turn_and_reverse_use_signed_translation() -> void:
	var config: Dictionary = _config()
	for speed: float in [-3.0, 3.0]:
		var model := TrackMotionModel.new(config)
		model.step(speed, 0.5, 0.4)
		_close(model.distance_m(TrackMotionModel.BeltSide.LEFT), (speed - 0.5 * config["track_width_m"] / 2.0) * 0.4)
		_close(model.distance_m(TrackMotionModel.BeltSide.RIGHT), (speed + 0.5 * config["track_width_m"] / 2.0) * 0.4)


func test_wheels_use_each_radius_and_wrapped_radians() -> void:
	var config: Dictionary = _config()
	var model := TrackMotionModel.new(config)
	model.step(0.2, 0.0, 1.0)
	for field: String in ["roadwheel_radius_m", "sprocket_radius_m", "idler_radius_m"]:
		_close(model.wheel_angle(TrackMotionModel.BeltSide.LEFT, config[field]), TAU - 0.2 / config[field])
	model.step(-0.4, 0.0, 1.0)
	_close(model.wheel_angle(TrackMotionModel.BeltSide.RIGHT, config["roadwheel_radius_m"]), 0.2 / config["roadwheel_radius_m"])


func test_uv_axis_sign_and_negative_distance_wrap() -> void:
	for axis: String in ["u", "v"]:
		for direction: float in [-1.0, 1.0]:
			var config: Dictionary = _config()
			config["track_uv_axis"] = axis
			config["track_uv_sign"] = direction
			config["track_uv_per_m"] = 0.5
			var model := TrackMotionModel.new(config)
			model.step(-5.0, 0.0, 1.0)
			var expected: Vector3 = Vector3(0.5, 0, 0) if axis == "u" else Vector3(0, 0.5, 0)
			assert_true(model.uv_offset(TrackMotionModel.BeltSide.LEFT).is_equal_approx(expected))
			model.step(0.5, 0.0, 1.0)
			var offset: Vector3 = model.uv_offset(TrackMotionModel.BeltSide.RIGHT)
			_close(offset.x if axis == "u" else offset.y, 0.75 if direction > 0.0 else 0.25)


func test_constant_motion_is_independent_of_frame_subdivision() -> void:
	var whole := TrackMotionModel.new(_config())
	var split := TrackMotionModel.new(_config())
	whole.step(3.0, -0.5, 2.0)
	for tick: int in 120:
		split.step(3.0, -0.5, 1.0 / 60.0)
	for side: TrackMotionModel.BeltSide in [TrackMotionModel.BeltSide.LEFT, TrackMotionModel.BeltSide.RIGHT]:
		_close(split.distance_m(side), whole.distance_m(side))
		assert_true(split.uv_offset(side).is_equal_approx(whole.uv_offset(side)))


func test_nonpositive_delta_does_not_advance() -> void:
	var model := TrackMotionModel.new(_config())
	model.step(10.0, 1.0, 0.0)
	model.step(10.0, 1.0, -1.0)
	_close(model.distance_m(TrackMotionModel.BeltSide.LEFT), 0.0)
	_close(model.distance_m(TrackMotionModel.BeltSide.RIGHT), 0.0)


func test_reload_keeps_distance_and_copies_config() -> void:
	var config: Dictionary = _config()
	var model := TrackMotionModel.new(config)
	model.step(0.2, 0.0, 1.0)
	config["wheel_rotation_sign"] = 1
	config["track_uv_axis"] = "u"
	model.configure(config)
	config["wheel_rotation_sign"] = -1
	_close(model.distance_m(TrackMotionModel.BeltSide.LEFT), 0.2)
	_close(model.wheel_angle(TrackMotionModel.BeltSide.LEFT, 0.4), 0.5)
	assert_true(model.uv_offset(TrackMotionModel.BeltSide.LEFT).x > 0.0)
	_close(model.uv_offset(TrackMotionModel.BeltSide.LEFT).y, 0.0)


func test_long_travel_keeps_small_signed_increments() -> void:
	var config: Dictionary = _config()
	var model := TrackMotionModel.new(config)
	model.step(10000000.0, 0.0, 1.0)
	model.step(-0.001, 0.0, 1.0)
	_close(model.distance_m(TrackMotionModel.BeltSide.LEFT), 9999999.999)
	var angle: float = model.wheel_angle(TrackMotionModel.BeltSide.LEFT, config["roadwheel_radius_m"])
	var uv: Vector3 = model.uv_offset(TrackMotionModel.BeltSide.LEFT)
	assert_true(angle >= 0.0 and angle < TAU)
	assert_true(uv.y >= 0.0 and uv.y < 1.0)
