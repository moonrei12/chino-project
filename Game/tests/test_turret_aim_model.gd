extends TestCase


func _model() -> TurretAimModel:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))
	return TurretAimModel.new(data["tanks"][0]["turret"])


func _direction(yaw_deg: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3.FORWARD


func test_godot_axes_and_shortest_wrap() -> void:
	assert_eq(TurretAimModel.target_yaw(Vector3.RIGHT), -90.0)
	assert_eq(TurretAimModel.target_yaw(Vector3.LEFT), 90.0)
	assert_eq(TurretAimModel.target_yaw(Vector3.FORWARD), 0.0)
	for sign_value: float in [-1.0, 1.0]:
		var model: TurretAimModel = _model()
		model.yaw_deg = 179.0 * sign_value
		model.step_yaw(_direction(-179.0 * sign_value), 0.05)
		assert_true(is_equal_approx(model.yaw_deg, 179.95 * sign_value), "cross seam by shortest path")
		model.step_yaw(_direction(-179.0 * sign_value), 1.0)
		assert_true(is_equal_approx(model.yaw_deg, -179.0 * sign_value), "no overshoot")


func test_constant_speed_and_frame_subdivision() -> void:
	for fps: int in [30, 60, 144]:
		var model: TurretAimModel = _model()
		for frame: int in fps:
			model.step_yaw(Vector3.RIGHT, 1.0 / fps)
		assert_true(is_equal_approx(model.yaw_deg, -19.0))
		assert_true(is_equal_approx(model.yaw_speed_dps, -19.0))
		assert_true(is_equal_approx(model.aim_error_deg, 71.0))
		model.step_yaw(Vector3.RIGHT, 0.0)
		assert_true(is_equal_approx(model.yaw_deg, -19.0))
		model.step_yaw(Vector3.ZERO, 1.0)
		assert_true(is_equal_approx(model.yaw_deg, -19.0))


func test_elevation_speed_limits_and_error() -> void:
	var model: TurretAimModel = _model()
	model.step_elevation(Vector3.UP, 0.5)
	assert_eq(model.elevation_deg, 6.0)
	model.step_elevation(Vector3.UP, 10.0)
	assert_eq(model.elevation_deg, 15.0)
	assert_eq(model.desired_elevation_deg, 90.0)
	assert_eq(model.aim_error_deg, 75.0)
	assert_true((Basis(Vector3.RIGHT, deg_to_rad(model.elevation_deg)) * Vector3.FORWARD).y > 0.0)
	model.step_elevation(Vector3.DOWN, 10.0)
	assert_eq(model.elevation_deg, -8.0)


func test_parent_relative_target_follows_hull() -> void:
	var model: TurretAimModel = _model()
	var hull: Basis = Basis(Vector3.UP, deg_to_rad(90.0))
	model.step_yaw(hull.inverse() * Vector3.FORWARD, 1.0)
	assert_eq(model.yaw_deg, -19.0)
	# Local yaw stays on the hull; this tick does not cancel the hull's 90 degrees.
	assert_true(is_equal_approx(rad_to_deg((hull * Basis(Vector3.UP, deg_to_rad(model.yaw_deg))).get_euler().y), 71.0))
