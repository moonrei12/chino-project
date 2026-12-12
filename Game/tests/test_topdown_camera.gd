extends TestCase


func _config() -> Dictionary:
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/camera.json"))
	return document["cameras"][0]


func test_initial_height_and_fixed_pitch_frame_target() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	assert_eq(model.height, config["default_height_m"])
	assert_eq(model.height, 12.0)
	var diagonal: Vector3 = Basis(Vector3.UP, deg_to_rad(45.0)) * Vector3(0.0, 12.0, 12.0 / tan(deg_to_rad(45.0)))
	assert_true(model.offset().is_equal_approx(diagonal), "quarter-view offset")
	assert_true(model.offset().x > 0.0 and model.offset().z > 0.0, "camera sits on the +X/+Z diagonal")
	assert_true(is_equal_approx(model.rotation().y, deg_to_rad(config["yaw_deg"])), "screen yaw is fixed")
	assert_eq(model.rotation().z, 0.0)
	var forward: Vector3 = -Basis.from_euler(model.rotation()).z
	assert_true(forward.is_equal_approx(-model.offset().normalized()))
	assert_true(is_equal_approx(rad_to_deg(-model.rotation().x), config["pitch_deg"]))
	model.zoom(2.0)
	assert_true(forward.is_equal_approx(-model.offset().normalized()), "zoom preserves aim and pitch")


func test_zoom_direction_fractional_steps_and_limits() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	model.zoom(0.5)
	assert_eq(model.height, config["default_height_m"] - config["zoom_step_m"] * 0.5)
	model.zoom(-0.5)
	assert_eq(model.height, config["default_height_m"])
	model.zoom(1000.0)
	assert_eq(model.height, config["min_height_m"])
	assert_eq(model.height, 8.0)
	model.zoom(-1000.0)
	assert_eq(model.height, config["max_height_m"])
	assert_eq(model.height, 20.0)


func test_follow_is_frame_rate_independent_and_no_overshoot() -> void:
	var model := TopdownCameraModel.new(_config())
	var start := Vector3(-20, 4, 12)
	var target := Vector3(30, -5, -40)
	var single: Vector3 = model.follow(start, target, 1.0)
	for fps: int in [30, 60, 144]:
		var position: Vector3 = start
		for frame: int in fps:
			position = model.follow(position, target, 1.0 / fps)
		assert_true(position.is_equal_approx(single), "fps=%d" % fps)
	assert_eq(model.follow(start, target, 0.0), start)
	assert_eq(model.follow(start, target, -1.0), start)
	assert_true(model.follow(start, target, 100.0).is_equal_approx(target))
	var intermediate: Vector3 = model.follow(start, target, 0.1)
	assert_true(intermediate.distance_to(target) < start.distance_to(target))
	assert_true(intermediate.distance_to(start) < target.distance_to(start))


func test_reload_preserves_zoom_then_clamps_new_limits() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	model.zoom(1.0)
	var previous: float = model.height
	config["follow_speed"] = 2.0
	model.configure(config)
	assert_eq(model.height, previous)
	config["min_height_m"] = previous + 1.0
	config["default_height_m"] = previous + 1.0
	model.configure(config)
	assert_eq(model.height, config["min_height_m"])


func test_mouse_look_ahead_deadzone_proportional_max_and_null() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	var tank := Vector3(10, 5, -7)
	var deadzone: float = config["look_ahead_mouse_deadzone_m"]
	var full_distance: float = config["look_ahead_mouse_full_distance_m"]
	assert_eq(model.look_ahead_offset(tank, tank, Vector3.ZERO), Vector3.ZERO)
	assert_eq(model.look_ahead_offset(tank, tank + Vector3(deadzone, -5, 0), Vector3.ZERO), Vector3.ZERO)
	var halfway: Vector3 = tank + Vector3((deadzone + full_distance) / 2.0, -5, 0)
	assert_true(model.look_ahead_offset(tank, halfway, Vector3.ZERO).is_equal_approx(Vector3.RIGHT * config["look_ahead_mouse_max_m"] / 2.0))
	for distance: float in [full_distance, full_distance * 10.0]:
		assert_true(model.look_ahead_offset(tank, tank + Vector3(0, -5, -distance), Vector3.ZERO).is_equal_approx(Vector3.FORWARD * config["look_ahead_mouse_max_m"]))
	assert_eq(model.look_ahead_offset(tank, null, Vector3.ZERO), Vector3.ZERO)


func test_velocity_look_ahead_and_combined_limit() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	assert_true(model.look_ahead_offset(Vector3.ZERO, null, Vector3(2, 100, 0)).is_equal_approx(Vector3.RIGHT * 2.0 * config["look_ahead_velocity_factor"]))
	assert_eq(model.look_ahead_offset(Vector3.ZERO, null, Vector3.UP * 100), Vector3.ZERO)
	assert_true(model.look_ahead_offset(Vector3.ZERO, null, Vector3.LEFT * 100).is_equal_approx(Vector3.LEFT * config["look_ahead_velocity_max_m"]))
	var combined: Vector3 = model.look_ahead_offset(Vector3.ZERO, Vector3.RIGHT * 100, Vector3.RIGHT * 100)
	assert_true(combined.is_equal_approx(Vector3.RIGHT * config["look_ahead_total_max_m"]))
	var diagonal: Vector3 = model.look_ahead_offset(Vector3.ZERO, Vector3.RIGHT * 100, Vector3.FORWARD * 100)
	assert_true(diagonal.is_equal_approx((Vector3.RIGHT * config["look_ahead_mouse_max_m"] + Vector3.FORWARD * config["look_ahead_velocity_max_m"]).limit_length(config["look_ahead_total_max_m"])))
	assert_true(model.look_ahead_offset(Vector3.ZERO, Vector3.RIGHT * 100, Vector3.LEFT * 100).is_equal_approx(Vector3.RIGHT * (config["look_ahead_mouse_max_m"] - config["look_ahead_velocity_max_m"])))


func test_step_frame_partition_consistency_and_null_return() -> void:
	var config: Dictionary = _config()
	# 1초 후에도 trauma가 남아 노이즈/감쇠의 분할 일관성을 검증한다.
	config["shake_decay_per_s"] = 0.25
	var single := TopdownCameraModel.new(config)
	var start := Vector3(-20, 4, 12)
	var tank := Vector3(30, -5, -40)
	var mouse := Vector3(50, 0, -40)
	var velocity := Vector3(4, 0, -2)
	var duration: float = 1.0
	single.shake(1.0)
	var expected_focus: Vector3 = single.step(start, tank, mouse, velocity, duration)
	for fps: int in [30, 60, 144]:
		var split := TopdownCameraModel.new(config)
		split.shake(1.0)
		var focus: Vector3 = start
		for frame: int in fps:
			focus = split.step(focus, tank, mouse, velocity, duration / fps)
		assert_true(focus.is_equal_approx(expected_focus), "focus fps=%d" % fps)
		assert_true(split.look_ahead.is_equal_approx(single.look_ahead), "look-ahead fps=%d" % fps)
		assert_true(is_equal_approx(split.trauma, single.trauma), "trauma fps=%d" % fps)
		assert_true(split.shake_offset().is_equal_approx(single.shake_offset()), "noise fps=%d" % fps)
		assert_true(is_equal_approx(split.shake_roll(), single.shake_roll()), "roll fps=%d" % fps)
	var before: Vector3 = single.look_ahead
	single.step(tank, tank, null, Vector3.ZERO, 0.1)
	assert_true(single.look_ahead.length() < before.length())
	single.step(tank, tank, null, Vector3.ZERO, 10.0)
	assert_true(single.look_ahead.is_zero_approx())


func test_shake_accumulates_clamps_decays_and_zero_is_exact() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	assert_eq(model.shake_offset(), Vector3.ZERO)
	assert_eq(model.shake_roll(), 0.0)
	model.shake(0.4)
	model.shake(0.3)
	assert_true(is_equal_approx(model.trauma, 0.7))
	model.shake(-1.0)
	assert_true(is_equal_approx(model.trauma, 0.7))
	model.shake(0.9)
	assert_eq(model.trauma, 1.0)
	model.step(Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 0.1)
	assert_true(is_equal_approx(model.trauma, 1.0 - config["shake_decay_per_s"] * 0.1))
	assert_true(not model.shake_offset().is_zero_approx())
	model.step(Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 10.0)
	assert_eq(model.trauma, 0.0)
	assert_eq(model.shake_offset(), Vector3.ZERO)
	assert_eq(model.shake_roll(), 0.0)


func test_shake_is_deterministic_bounded_quadratic_and_does_not_change_focus() -> void:
	var config: Dictionary = _config()
	var shaken := TopdownCameraModel.new(config)
	var calm := TopdownCameraModel.new(config)
	var half := TopdownCameraModel.new(config)
	var shaken_focus := Vector3.ZERO
	var calm_focus := Vector3.ZERO
	for frame: int in 60:
		shaken.shake(1.0)
		shaken_focus = shaken.step(shaken_focus, Vector3(10, 2, -10), Vector3.RIGHT * 30, Vector3.RIGHT, 0.01)
		calm_focus = calm.step(calm_focus, Vector3(10, 2, -10), Vector3.RIGHT * 30, Vector3.RIGHT, 0.01)
		half.step(Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 0.01)
		half.shake(shaken.trauma / 2.0 - half.trauma)
		assert_eq(shaken_focus, calm_focus, "shake must not enter tracking state")
		assert_eq(shaken.look_ahead, calm.look_ahead)
		assert_true(shaken.shake_offset().length() <= config["shake_max_offset_m"] * shaken.trauma * shaken.trauma)
		assert_true(absf(shaken.shake_roll()) <= deg_to_rad(config["shake_max_roll_deg"]) * shaken.trauma * shaken.trauma)
		assert_true(half.shake_offset().is_equal_approx(shaken.shake_offset() / 4.0))
		assert_eq(shaken.shake_offset(), shaken.shake_offset(), "reading noise does not advance time")
	config["shake_max_roll_deg"] = 0.0
	shaken.configure(config)
	assert_eq(shaken.shake_roll(), 0.0)


func test_nonpositive_delta_preserves_state_and_reload_clamps_look_ahead() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	model.step(Vector3.ZERO, Vector3.ZERO, Vector3.RIGHT * 100, Vector3.ZERO, 1.0)
	model.shake(0.5)
	var before: Vector3 = model.look_ahead
	var noise_before: Vector3 = model.shake_offset()
	for delta: float in [0.0, -1.0]:
		assert_eq(model.step(Vector3.ONE, Vector3.ZERO, null, Vector3.ZERO, delta), Vector3.ONE)
		assert_eq(model.look_ahead, before)
		assert_eq(model.trauma, 0.5)
		assert_eq(model.shake_offset(), noise_before)
	config["look_ahead_total_max_m"] = 1.0
	model.configure(config)
	assert_true(model.look_ahead.length() <= 1.0)
