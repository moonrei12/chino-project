extends TestCase


func _config() -> Dictionary:
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/camera.json"))
	return document["cameras"][0]


func test_initial_height_and_fixed_pitch_frame_target() -> void:
	var config: Dictionary = _config()
	var model := TopdownCameraModel.new(config)
	assert_eq(model.height, config["default_height_m"])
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
	model.zoom(-1000.0)
	assert_eq(model.height, config["max_height_m"])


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
