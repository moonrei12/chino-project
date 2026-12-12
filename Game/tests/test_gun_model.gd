extends TestCase


func _tank() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))["tanks"][0]


func _coax() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))["weapons"][1]


func _model() -> GunModel:
	var tank: Dictionary = _tank()
	return GunModel.new(tank["main_gun"], _coax(), tank["fire_control"])


func test_reload_refuses_until_complete() -> void:
	var model: GunModel = _model()
	assert_eq(model.reload_progress, 1.0)
	assert_true(model.try_fire_main())
	assert_eq(model.reload_remaining, 6.0)
	assert_eq(model.reload_progress, 0.0)
	assert_true(not model.try_fire_main())
	model.step(3.0)
	assert_eq(model.reload_progress, 0.5)
	assert_true(not model.try_fire_main())
	model.step(3.0)
	assert_eq(model.reload_remaining, 0.0)
	assert_eq(model.reload_progress, 1.0)
	assert_true(model.try_fire_main())


func test_recoil_launch_pose_and_curve_boundaries() -> void:
	var model: GunModel = _model()
	assert_eq(model.recoil_offset, 0.0)
	assert_eq(model.recoil_at(0.0), 0.0)
	assert_true(is_equal_approx(model.recoil_at(0.055), 0.23))
	assert_true(is_equal_approx(model.recoil_at(0.055 / 2.0), 0.23 * 0.875))
	assert_true(is_equal_approx(model.recoil_at((0.055 + 0.72) / 2.0), 0.23 / 2.0))
	assert_eq(model.recoil_at(0.72), 0.0)
	assert_eq(model.recoil_at(1.0), 0.0)
	assert_true(model.try_fire_main())
	assert_true(is_equal_approx(model.recoil_offset, 0.23 * 0.08))
	model.step(0.055)
	assert_true(is_equal_approx(model.recoil_offset, 0.23))
	model.step(0.72)
	assert_eq(model.recoil_offset, 0.0)


func test_short_cycle_and_minimum_reload_are_data_driven() -> void:
	var tank: Dictionary = _tank()
	tank["main_gun"]["recoil_cycle_s"] = 0.1
	tank["main_gun"]["reload_s"] = 0.01
	var model := GunModel.new(tank["main_gun"], _coax(), tank["fire_control"])
	assert_true(is_equal_approx(model.recoil_at(0.03), 0.23))
	assert_eq(model.recoil_at(0.1), 0.0)
	model.try_fire_main()
	assert_eq(model.reload_remaining, 0.1)


func test_coax_interval_release_and_frame_subdivision() -> void:
	var model: GunModel = _model()
	assert_eq(model.step_coax(true, 0.01), 1)
	assert_eq(model.step_coax(true, 0.08), 0)
	assert_eq(model.step_coax(false, 0.005), 0)
	assert_eq(model.step_coax(true, 0.001), 0, "repress cannot skip cooldown")
	assert_eq(model.step_coax(true, 0.01), 1)
	assert_eq(model.step_coax(false, 10.0), 0)
	assert_eq(model.step_coax(true, 0.01), 1, "idle does not accumulate shots")
	for fps: int in [30, 60, 144]:
		model = _model()
		var shots: int = 0
		for frame: int in fps * 3:
			shots += model.step_coax(true, 1.0 / fps)
		assert_eq(shots, 30, "%d FPS" % fps)
	model = _model()
	assert_eq(model.step_coax(true, 0.35), 4, "long physics tick catches up")


func test_dispersion_state_and_seeded_cone() -> void:
	var model: GunModel = _model()
	assert_eq(model.dispersion_deg, 2.46)
	model.step_dispersion(0.0, 0.0, 19.0, 1.0)
	assert_eq(model.dispersion_deg, 3.44)
	model.step_dispersion(1.0, 0.0, 0.0, 1.0)
	assert_eq(model.dispersion_deg, 25.0)
	model.step_dispersion(0.0, 0.0, 0.0, 0.1)
	assert_true(is_equal_approx(model.dispersion_deg, 14.5))
	model.step_dispersion(0.0, 26.0, 0.0, 1.0)
	assert_eq(model.dispersion_deg, 25.0, "pivoting hull counts as movement")
	var first: RandomNumberGenerator = SeededRng.make_rng(123, "weapons")
	var second: RandomNumberGenerator = SeededRng.make_rng(123, "weapons")
	var basis: Basis = Basis(Vector3.UP, 1.0) * Basis(Vector3.RIGHT, 0.2)
	for sample: int in 100:
		var direction: Vector3 = GunModel.spread_direction(basis, 25.0, first)
		assert_eq(direction, GunModel.spread_direction(basis, 25.0, second))
		assert_true(is_equal_approx(direction.length(), 1.0))
		assert_true(rad_to_deg(direction.angle_to(-basis.z)) <= 25.0)
	assert_true(GunModel.spread_direction(basis, 0.0, first).is_equal_approx(-basis.z))


func test_reconfigure_does_not_reset_reload() -> void:
	var model: GunModel = _model()
	model.try_fire_main()
	model.step(2.0)
	var tank: Dictionary = _tank()
	model.configure(tank["main_gun"], _coax(), tank["fire_control"])
	assert_eq(model.reload_remaining, 4.0)
	assert_true(not model.try_fire_main())
