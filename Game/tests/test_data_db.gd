extends TestCase


## Exercise the actual autoload wrapper without touching project files or the scene tree.
class MemoryDataDB:
	extends "res://systems/data/data_db.gd"
	var sources: Dictionary = {}

	func _read_sources() -> Dictionary:
		return {"sources": sources.duplicate(true), "errors": []}


func _documents() -> Dictionary:
	var documents: Dictionary = {}
	for table: String in DataSchema.VERSIONS:
		var file := FileAccess.open("res://data/" + table + ".json", FileAccess.READ)
		assert_true(file != null, "fixture file: " + table)
		if file == null:
			return {}
		var parser := JSON.new()
		assert_eq(parser.parse(file.get_as_text()), OK, "fixture JSON: " + table)
		file.close()
		documents[table] = parser.data
	return documents


func _sources(documents: Dictionary) -> Dictionary:
	var sources: Dictionary = {}
	for table: String in documents:
		sources[table + ".json"] = JSON.stringify(documents[table])
	return sources


func _assert_rejected(documents: Dictionary, diagnostic: String) -> void:
	var catalog := DataCatalog.new()
	assert_true(not catalog.load_sources(_sources(documents)), "must reject " + diagnostic)
	assert_true("\n".join(catalog.get_errors()).contains(diagnostic), str(catalog.get_errors()))
	assert_true(catalog.get_records("tanks").is_empty(), "failed initial load publishes nothing")


func test_shipped_data_and_lookup() -> void:
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(_documents())), str(catalog.get_errors()))
	assert_true(catalog.has_record("tank_tiger_test"))
	assert_true(catalog.has_record("camera_topdown"))
	assert_eq(catalog.get_records("cameras").size(), 1)
	assert_eq(catalog.get_records("crew").size(), 4)
	assert_eq(catalog.get_records("roles").size(), 4)
	assert_eq(catalog.get_records("ammo").size(), 2)
	assert_eq(catalog.get_record("missing"), {})
	assert_eq(catalog.get_records("missing"), [])
	var runner: Dictionary = catalog.get_record("enemy_zombie_runner")
	var walker: Dictionary = catalog.get_record("enemy_zombie_walker")
	assert_eq(runner.get("limbs"), walker.get("limbs"))
	assert_true(runner.get("limbs") is Array)


func test_getters_return_deep_copies() -> void:
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(_documents())))
	var runner: Dictionary = catalog.get_record("enemy_zombie_runner")
	var original_hp: Variant = runner["limbs"][0]["hp"]
	runner["limbs"][0]["hp"] = 999
	var rows: Array[Dictionary] = catalog.get_records("enemies")
	rows[0]["limbs"].clear()
	assert_eq(catalog.get_record("enemy_zombie_runner")["limbs"][0]["hp"], original_hp)
	assert_eq(catalog.get_record("enemy_zombie_walker")["limbs"][0]["hp"], original_hp)


func test_invalid_json_reports_file_and_line() -> void:
	var sources: Dictionary = _sources(_documents())
	sources["crew.json"] = "{\n invalid"
	var catalog := DataCatalog.new()
	assert_true(not catalog.load_sources(sources))
	assert_true("\n".join(catalog.get_errors()).contains("crew.json:"))


func test_missing_file_and_unknown_file() -> void:
	for table: String in ["tanks", "crew", "weapons", "enemies", "buildings", "camera"]:
		var missing: Dictionary = _documents()
		missing.erase(table)
		_assert_rejected(missing, table + ".json: missing required file")
	var documents: Dictionary = _documents()
	documents["typo"] = {}
	_assert_rejected(documents, "typo.json: unknown data file")


func test_camera_required_fields_and_ranges() -> void:
	for field: String in ["default_height_m", "min_height_m", "max_height_m", "zoom_step_m", "follow_speed", "pitch_deg", "fov_deg", "look_ahead_mouse_full_distance_m", "look_ahead_speed", "shake_decay_per_s", "shake_frequency_hz"]:
		var documents: Dictionary = _documents()
		documents["camera"]["cameras"][0].erase(field)
		_assert_rejected(documents, field + ": missing required field")
		documents = _documents()
		documents["camera"]["cameras"][0][field] = 0
		_assert_rejected(documents, field + ": expected")
	for values: Array in [[40, 10, 22], [10, 40, 5], [10, 40, 50]]:
		var documents: Dictionary = _documents()
		var camera: Dictionary = documents["camera"]["cameras"][0]
		camera["min_height_m"] = values[0]
		camera["max_height_m"] = values[1]
		camera["default_height_m"] = values[2]
		_assert_rejected(documents, "expected min_height_m <= default_height_m <= max_height_m")
	var documents: Dictionary = _documents()
	documents["camera"]["cameras"][0]["pitch_deg"] = 90
	_assert_rejected(documents, "pitch_deg: expected camera_pitch")
	documents = _documents()
	documents["camera"]["cameras"][0].erase("yaw_deg")
	_assert_rejected(documents, "yaw_deg: missing required field")
	documents = _documents()
	documents["camera"]["cameras"][0]["yaw_deg"] = "45"
	_assert_rejected(documents, "yaw_deg: expected number")
	documents = _documents()
	documents["camera"]["cameras"][0]["fov_deg"] = 180
	_assert_rejected(documents, "fov_deg: expected camera_fov")
	documents = _documents()
	documents["camera"]["_meta"]["version"] = 1
	_assert_rejected(documents, "unsupported version")


func test_camera_look_ahead_and_shake_constraints() -> void:
	var optional_effects: Array[String] = [
		"look_ahead_mouse_max_m", "look_ahead_mouse_deadzone_m", "look_ahead_velocity_factor",
		"look_ahead_velocity_max_m", "look_ahead_total_max_m", "shake_max_offset_m",
		"shake_max_roll_deg", "fire_shake_strength",
	]
	for field: String in optional_effects:
		var documents: Dictionary = _documents()
		documents["camera"]["cameras"][0].erase(field)
		_assert_rejected(documents, field + ": missing required field")
		for invalid: Variant in [-0.1, true, "1"]:
			documents = _documents()
			documents["camera"]["cameras"][0][field] = invalid
			_assert_rejected(documents, field + ": expected")
	for deadzone: float in [20.0, 21.0]:
		var documents: Dictionary = _documents()
		documents["camera"]["cameras"][0]["look_ahead_mouse_deadzone_m"] = deadzone
		documents["camera"]["cameras"][0]["look_ahead_mouse_full_distance_m"] = 20.0
		_assert_rejected(documents, "expected look_ahead_mouse_deadzone_m < look_ahead_mouse_full_distance_m")
	var documents: Dictionary = _documents()
	documents["camera"]["cameras"][0]["fire_shake_strength"] = 1.1
	_assert_rejected(documents, "fire_shake_strength: expected ratio")
	# 0으로 각 효과를 끌 수 있다(roll 포함).
	documents = _documents()
	for field: String in optional_effects:
		documents["camera"]["cameras"][0][field] = 0.0
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)), str(catalog.get_errors()))


func test_tank_drive_required_fields_and_ranges() -> void:
	for field: String in ["yaw_accel", "friction_decel_mps2", "moving_turn_reduction", "collision_size_m", "collision_center_m"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["hull"].erase(field)
		_assert_rejected(documents, field + ": missing required field")
	for field: String in ["yaw_accel", "friction_decel_mps2"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["hull"][field] = 0
		_assert_rejected(documents, field + ": expected positive")
	for invalid: Variant in [-0.1, 1.1, true, "0.5"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["hull"]["moving_turn_reduction"] = invalid
		_assert_rejected(documents, "moving_turn_reduction: expected ratio")
	var documents: Dictionary = _documents()
	documents["tanks"]["_meta"]["version"] = 3
	_assert_rejected(documents, "unsupported version")


func test_jolt_drive_requires_all_settings_and_version_5() -> void:
	var documents: Dictionary = _documents()
	documents["tanks"]["_meta"]["version"] = 4
	_assert_rejected(documents, "unsupported version")
	documents = _documents()
	var tank: Dictionary = documents["tanks"]["tanks"][0]
	var settings: Dictionary = tank["jolt_drive"]
	tank.erase("jolt_drive")
	_assert_rejected(documents, "jolt_drive: missing required field")
	tank["jolt_drive"] = settings
	var groups: Array[Dictionary] = [settings]
	for key: String in settings:
		if settings[key] is Dictionary:
			groups.append(settings[key])
	for group: Dictionary in groups:
		for key: String in group.keys():
			if key.begins_with("_"):
				continue
			var original: Variant = group[key]
			group.erase(key)
			_assert_rejected(documents, key + ": missing required field")
			if original is float or original is int:
				group[key] = -1
				_assert_rejected(documents, key)
			group[key] = original


func test_jolt_drive_ranges_and_curve_knots() -> void:
	var documents: Dictionary = _documents()
	var drive: Dictionary = documents["tanks"]["tanks"][0]["jolt_drive"]
	for invalid: Array in [
		[drive, "center_of_mass_y_m", 2], [drive, "inner_track_ratio", 0],
		[drive, "inner_track_ratio", 1.01], [drive.engine, "min_rpm", 1000],
		[drive.engine, "max_rpm", 3500], [drive.engine, "inertia_kg_m2", 0],
		[drive.engine, "torque_curve", [[0, 1], [1, 1.1]]],
		[drive.engine, "torque_curve", [[0, 1], [0.8, 1]]],
		[drive.transmission, "shift_up_rpm", 1000], [drive.transmission, "gear_ratios", []],
		[drive.transmission, "gear_ratios", [4, 0]], [drive.transmission, "reverse_gear_ratios", [1]],
		[drive.transmission, "clutch_strength", 0], [drive.tracks, "differential_ratio", 0],
		[drive.tracks, "inertia_kg_m2", 0], [drive.wheel_friction, "solver_iterations", 1.5],
		[drive.wheel_friction, "pivot_lateral_scale", 2], [drive.wheel_friction, "slip_speed_floor_mps", 0],
		[drive.wheel_friction, "lateral_deg", [[0, 1], [91, 1]]],
		[drive.wheel_friction, "longitudinal", [[0, 0.5], [0, 1]]],
		[drive.wheel_friction, "longitudinal", [[0, 1], [1, -1]]],
		[drive.wheel_friction, "longitudinal", [[0, 1], ["a", 1]]],
		[drive.wheel_friction, "longitudinal", [[0, 1], [1]]],
	]:
		var group: Dictionary = invalid[0]
		var key: String = invalid[1]
		var original: Variant = group[key]
		group[key] = invalid[2]
		_assert_rejected(documents, key)
		group[key] = original


func test_tank_weapons_required_fields_and_ranges() -> void:
	for group: String in ["main_gun", "fire_control", "audio"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0].erase(group)
		_assert_rejected(documents, group + ": missing required field")
	for field: String in ["recoil_cycle_s", "recoil_kick_s", "minimum_reload_s", "hull_recoil_decay_per_s", "muzzle_flash_s", "muzzle_flash_range_m", "cannon_audio_range_m", "cannon_audio_unit_size_m"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["main_gun"].erase(field)
		_assert_rejected(documents, field + ": missing required field")
		documents = _documents()
		documents["tanks"]["tanks"][0]["main_gun"][field] = 0
		_assert_rejected(documents, field + ": expected positive")
	for value: float in [0.0, 1.0, -0.1, 1.1]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["main_gun"]["recoil_kick_cycle_ratio"] = value
		_assert_rejected(documents, "recoil_kick_cycle_ratio: expected open_ratio")
	for field: String in ["recoil_initial_ratio", "cannon_volume"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["main_gun"][field] = 1.1
		_assert_rejected(documents, field + ": expected ratio")
	for field: String in ["hull_recoil_velocity_mps", "muzzle_flash_energy"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["main_gun"][field] = -1
		_assert_rejected(documents, field + ": expected nonnegative")
	for field: String in ["moving_speed_threshold_mps", "turning_threshold_dps"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["fire_control"].erase(field)
		_assert_rejected(documents, field + ": missing required field")
	var documents: Dictionary = _documents()
	documents["tanks"]["tanks"][0]["turret"].erase("elevation_rate_dps")
	_assert_rejected(documents, "elevation_rate_dps: missing required field")
	documents = _documents()
	documents["tanks"]["tanks"][0]["main_gun"]["muzzle_flash_color"] = [1, 2, 0]
	_assert_rejected(documents, "muzzle_flash_color[1]: expected ratio")

func test_running_gear_required_fields_and_ranges() -> void:
	var fields: Array[String] = ["track_width_m", "roadwheel_radius_m", "sprocket_radius_m", "idler_radius_m", "track_uv_per_m", "track_uv_axis", "track_uv_sign", "wheel_rotation_sign"]
	var documents: Dictionary = _documents()
	documents["tanks"]["tanks"][0].erase("running_gear")
	_assert_rejected(documents, "running_gear: missing required field")
	for field: String in fields:
		documents = _documents()
		documents["tanks"]["tanks"][0]["running_gear"].erase(field)
		_assert_rejected(documents, field + ": missing required field")
	for field: String in ["track_width_m", "roadwheel_radius_m", "sprocket_radius_m", "idler_radius_m", "track_uv_per_m"]:
		for invalid: Variant in [0, -1, true, "0.5"]:
			documents = _documents()
			documents["tanks"]["tanks"][0]["running_gear"][field] = invalid
			_assert_rejected(documents, field + ": expected positive")
	for invalid: Variant in ["x", "V", 1, true]:
		documents = _documents()
		documents["tanks"]["tanks"][0]["running_gear"]["track_uv_axis"] = invalid
		_assert_rejected(documents, "track_uv_axis: expected uv_axis")
	for field: String in ["track_uv_sign", "wheel_rotation_sign"]:
		for invalid: Variant in [0, 2, -2, 0.5, true, "-1"]:
			documents = _documents()
			documents["tanks"]["tanks"][0]["running_gear"][field] = invalid
			_assert_rejected(documents, field + ": expected direction_sign")
	documents = _documents()
	documents["tanks"]["_meta"]["version"] = 3
	_assert_rejected(documents, "unsupported version")


func test_weapon_cones_and_coax_data() -> void:
	var documents: Dictionary = _documents()
	var coax: Dictionary = documents["weapons"]["weapons"][1]
	assert_eq(coax["rpm"], 600.0)
	assert_eq(coax["spread_deg"], 0.18)
	assert_eq(coax["range_m"], 350.0)
	coax["spread_deg"] = 90.0
	_assert_rejected(documents, "spread_deg: expected cone")
	documents = _documents()
	documents["tanks"]["tanks"][0]["fire_control"]["moving_cone_deg"] = 90
	_assert_rejected(documents, "moving_cone_deg: expected cone")

func test_running_gear_accepts_both_axes_and_direction_signs() -> void:
	for axis: String in ["u", "v"]:
		for direction: int in [-1, 1]:
			var documents: Dictionary = _documents()
			var gear: Dictionary = documents["tanks"]["tanks"][0]["running_gear"]
			gear["track_uv_axis"] = axis
			gear["track_uv_sign"] = direction
			gear["wheel_rotation_sign"] = direction
			var catalog := DataCatalog.new()
			assert_true(catalog.load_sources(_sources(documents)), str(catalog.get_errors()))

func test_suspension_required_fields_and_ranges() -> void:
	var shape: Dictionary = DataSchema.record_shape("tanks")["suspension"]
	for field: String in shape:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["suspension"].erase(field)
		_assert_rejected(documents, field + ": missing required field")
		documents = _documents()
		documents["tanks"]["tanks"][0]["suspension"][field] = -1
		_assert_rejected(documents, field + ": expected")
	for field: String in ["max_pitch_deg", "max_roll_deg", "maximum_ground_angle_deg"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["suspension"][field] = 90
		_assert_rejected(documents, field + ": expected acute_angle")
	for invalid: Variant in [0, 1.1, true, "0.25"]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["suspension"]["minimum_normal_alignment"] = invalid
		_assert_rejected(documents, "minimum_normal_alignment: expected positive_ratio")
	var documents: Dictionary = _documents()
	documents["tanks"]["tanks"][0]["suspension"]["wheels_per_side"] = 8.5
	_assert_rejected(documents, "wheels_per_side: expected positive_int")
	documents = _documents()
	documents["tanks"]["tanks"][0].erase("suspension")
	_assert_rejected(documents, "suspension: missing required field")


func test_tank_collision_vectors() -> void:
	for field: String in ["collision_size_m", "collision_center_m"]:
		for invalid: Variant in [[1, 2], [1, 2, 3, 4], "1,2,3", [1, true, 3]]:
			var documents: Dictionary = _documents()
			documents["tanks"]["tanks"][0]["hull"][field] = invalid
			_assert_rejected(documents, field)
	for invalid: float in [0.0, -1.0]:
		var documents: Dictionary = _documents()
		documents["tanks"]["tanks"][0]["hull"]["collision_size_m"] = [1, invalid, 3]
		_assert_rejected(documents, "collision_size_m[1]: expected positive")
	var errors: Array[String] = []
	DataSchema.validate([0, -1, 0], "vector3", "center", {}, errors)
	assert_true(errors.is_empty(), "center allows zero and negative coordinates")
	DataSchema.validate([0, INF, 0], "vector3", "center", {}, errors)
	DataSchema.validate([1, NAN, 1], "positive_vector3", "size", {}, errors)
	assert_eq(errors.size(), 2)


func test_root_metadata_and_version() -> void:
	var documents: Dictionary = _documents()
	documents["crew"] = []
	_assert_rejected(documents, "crew.json: expected root object")
	documents = _documents()
	documents["crew"].erase("_meta")
	_assert_rejected(documents, "crew.json._meta: expected object")
	documents = _documents()
	documents["crew"]["_meta"]["table"] = "tanks"
	_assert_rejected(documents, "must match filename")
	documents = _documents()
	documents["crew"]["_meta"]["version"] = 99
	_assert_rejected(documents, "unsupported version")
	documents["crew"]["_meta"]["version"] = true
	_assert_rejected(documents, "expected positive_int")


func test_collection_and_row_shapes() -> void:
	var documents: Dictionary = _documents()
	documents["crew"].erase("roles")
	_assert_rejected(documents, "crew.json.roles: expected array")
	documents = _documents()
	documents["crew"]["crew"] = {}
	_assert_rejected(documents, "crew.json.crew: expected array")
	documents = _documents()
	documents["crew"]["crew"][0] = null
	_assert_rejected(documents, "crew.json.crew[0]: expected object")
	documents = _documents()
	documents["crew"]["crews"] = []
	_assert_rejected(documents, "unknown collection")


func test_ids_and_duplicates() -> void:
	var documents: Dictionary = _documents()
	documents["crew"]["crew"][0]["id"] = "Crew-bad"
	_assert_rejected(documents, "invalid ID")
	documents["crew"]["crew"][0]["id"] = "wpn_wrong_kind"
	_assert_rejected(documents, "invalid ID")
	documents["crew"]["crew"][0]["id"] = "crew_role_wrong_kind"
	_assert_rejected(documents, "invalid ID")
	documents["crew"]["crew"][0]["id"] = 42
	_assert_rejected(documents, ".id: expected string")
	documents = _documents()
	documents["crew"]["crew"].append(documents["crew"]["crew"][0].duplicate(true))
	_assert_rejected(documents, "duplicate ID")


func test_required_unknown_nested_and_optional_fields() -> void:
	var documents: Dictionary = _documents()
	documents["crew"]["crew"][0].erase("hp")
	_assert_rejected(documents, ".hp: missing required field")
	documents = _documents()
	documents["crew"]["crew"][0]["stats"]["aim"] = "60"
	_assert_rejected(documents, ".stats.aim: expected stat")
	documents = _documents()
	documents["crew"]["crew"][0]["typo"] = 1
	_assert_rejected(documents, ".typo: unknown field")
	documents = _documents()
	documents["tanks"]["tanks"][0]["hull"]["pivot_turn"] = 1
	_assert_rejected(documents, "pivot_turn: expected bool")
	documents = _documents()
	documents["weapons"]["weapons"][0]["arc_deg"] = "wide"
	_assert_rejected(documents, "arc_deg: expected positive")


func test_numeric_ranges_and_integer_fields() -> void:
	var documents: Dictionary = _documents()
	documents["crew"]["crew"][0]["hp"] = -1
	_assert_rejected(documents, ".hp: expected positive")
	documents["crew"]["crew"][0]["hp"] = true
	_assert_rejected(documents, ".hp: expected positive")
	documents = _documents()
	documents["crew"]["crew"][0]["stats"]["aim"] = 101
	_assert_rejected(documents, ".stats.aim: expected stat")
	documents = _documents()
	documents["weapons"]["weapons"][1]["magazine"] = 1.5
	_assert_rejected(documents, ".magazine: expected positive_int")


func test_nonfinite_numbers_rejected_by_schema() -> void:
	var errors: Array[String] = []
	DataSchema.validate(INF, "number", "value", {}, errors)
	DataSchema.validate(NAN, "nonnegative", "value", {}, errors)
	assert_eq(errors.size(), 2)


func test_reference_ids_require_correct_collection() -> void:
	var documents: Dictionary = _documents()
	documents["crew"]["crew"][0]["weapon_id"] = "wpn_missing"
	_assert_rejected(documents, ".weapon_id: expected ref:weapons")
	documents["crew"]["crew"][0]["weapon_id"] = "ammo_88_he"
	_assert_rejected(documents, ".weapon_id: expected ref:weapons")
	documents = _documents()
	documents["tanks"]["tanks"][0]["seats"][0]["role"] = "crew_dummy_01"
	_assert_rejected(documents, ".role: expected ref:roles")
	documents = _documents()
	documents["tanks"]["tanks"][0]["weapons"][0]["ammo"][0] = "wpn_mp40"
	_assert_rejected(documents, ".ammo[0]: expected ref:ammo")
	documents = _documents()
	documents["buildings"]["buildings"][0]["wall_material"] = "mat_missing"
	_assert_rejected(documents, ".wall_material: expected ref:materials")


func test_same_as_forward_chain_and_nested_fields() -> void:
	var documents: Dictionary = _documents()
	var enemies: Array = documents["enemies"]["enemies"]
	var third: Dictionary = enemies[1].duplicate(true)
	third["id"] = "enemy_zombie_third"
	third["limbs"] = "same_as:enemy_zombie_runner"
	third["attack"]["damage"] = "same_as:enemy_zombie_runner"
	enemies[1]["attack"]["damage"] = "same_as:enemy_zombie_walker"
	enemies.push_front(third)
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)), str(catalog.get_errors()))
	assert_eq(catalog.get_record(third["id"]).get("limbs"), catalog.get_record("enemy_zombie_walker").get("limbs"))
	assert_eq(catalog.get_record(third["id"])["attack"]["damage"], enemies[1]["attack"]["damage"])
	assert_eq(catalog.get_record(third["id"])["attack"]["interval_s"], third["attack"]["interval_s"])


func test_same_as_nested_array_path_through_inherited_parent() -> void:
	var documents: Dictionary = _documents()
	var enemies: Array = documents["enemies"]["enemies"]
	var third: Dictionary = enemies[0].duplicate(true)
	third["id"] = "enemy_zombie_third"
	third["limbs"][0]["hp"] = "same_as:enemy_zombie_runner"
	enemies.push_front(third)
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)), str(catalog.get_errors()))
	assert_eq(catalog.get_record(third["id"]).get("limbs"), catalog.get_record("enemy_zombie_walker").get("limbs"))


func test_same_as_different_fields_are_not_a_cycle() -> void:
	var documents: Dictionary = _documents()
	var crew: Array = documents["crew"]["crew"]
	crew[0]["hp"] = "same_as:crew_dummy_02"
	crew[1]["stats"] = "same_as:crew_dummy_01"
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)), str(catalog.get_errors()))


func test_same_as_missing_foreign_and_missing_field() -> void:
	var documents: Dictionary = _documents()
	documents["enemies"]["enemies"][1]["limbs"] = "same_as:enemy_missing"
	_assert_rejected(documents, "same_as target must exist in the same collection")
	documents["enemies"]["enemies"][1]["limbs"] = "same_as:prop_car_wreck"
	_assert_rejected(documents, "same_as target must exist in the same collection")
	documents = _documents()
	documents["weapons"]["weapons"][0]["arc_deg"] = "same_as:wpn_mp40"
	_assert_rejected(documents, "same_as source field is missing")


func test_same_as_cycles() -> void:
	var documents: Dictionary = _documents()
	documents["enemies"]["enemies"][0]["limbs"] = "same_as:enemy_zombie_runner"
	_assert_rejected(documents, "same_as cycle")
	documents = _documents()
	documents["crew"]["crew"][0]["hp"] = "same_as:crew_dummy_01"
	_assert_rejected(documents, "same_as cycle")


func test_same_as_resolved_value_is_validated() -> void:
	var documents: Dictionary = _documents()
	documents["enemies"]["enemies"][0]["limbs"] = "not an array"
	_assert_rejected(documents, ".limbs: expected array")
	documents = _documents()
	documents["crew"]["crew"][0]["weapon_id"] = "same_as:crew_dummy_02"
	documents["crew"]["crew"][1]["weapon_id"] = "wpn_missing"
	_assert_rejected(documents, ".weapon_id: expected ref:weapons")


func test_weapon_and_tank_constraints() -> void:
	var documents: Dictionary = _documents()
	documents["weapons"]["weapons"][0].erase("muzzle_velocity_mps")
	_assert_rejected(documents, "required for weapon type")
	documents = _documents()
	documents["weapons"]["weapons"][1].erase("magazine")
	_assert_rejected(documents, "required for weapon type")
	documents = _documents()
	documents["tanks"]["tanks"][0]["turret"]["elevation_min"] = 90
	_assert_rejected(documents, "elevation_min exceeds elevation_max")


func test_footprint_and_floors() -> void:
	var documents: Dictionary = _documents()
	documents["buildings"]["buildings"][0]["footprint_m"] = [10]
	_assert_rejected(documents, "expected footprint")
	documents = _documents()
	documents["buildings"]["buildings"][0]["floors"] = [0, 0]
	_assert_rejected(documents, "duplicate floor")
	documents["buildings"]["buildings"][0]["floors"] = [0.5]
	_assert_rejected(documents, "expected int")


func test_failed_reload_preserves_snapshot_and_recovery_clears_errors() -> void:
	var documents: Dictionary = _documents()
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)))
	var before: Dictionary = catalog.get_record("crew_dummy_01")
	documents["crew"]["crew"][0]["hp"] = 432
	documents["weapons"]["weapons"].clear()
	assert_true(not catalog.load_sources(_sources(documents)))
	assert_eq(catalog.get_record("crew_dummy_01"), before)
	assert_true(catalog.has_record("wpn_mp40"))
	var errors: Array[String] = catalog.get_errors()
	errors.clear()
	assert_true(not catalog.get_errors().is_empty())
	documents["weapons"] = _documents()["weapons"]
	assert_true(catalog.load_sources(_sources(documents)))
	assert_eq(catalog.get_record("crew_dummy_01")["hp"], 432)
	assert_true(catalog.get_errors().is_empty())


func test_reload_replaces_removed_records_and_rebuilds_inheritance() -> void:
	var documents: Dictionary = _documents()
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(documents)))
	documents["crew"]["crew"].pop_back()
	documents["enemies"]["enemies"][0]["limbs"][0]["hp"] = 123
	assert_true(catalog.load_sources(_sources(documents)))
	assert_true(not catalog.has_record("crew_dummy_04"))
	assert_eq(catalog.get_record("enemy_zombie_runner")["limbs"][0]["hp"], 123)


func test_autoload_startup_change_detection_and_signals() -> void:
	var db := MemoryDataDB.new()
	var documents: Dictionary = _documents()
	db.sources = _sources(documents)
	var events: Array[String] = []
	db.data_reloaded.connect(func() -> void: events.append("reloaded"))
	assert_true(not db.is_loaded())
	db._ready()
	assert_true(db.is_loaded())
	assert_eq(events.size(), 1)
	assert_true(not db.reload_if_changed())
	assert_eq(events.size(), 1)
	# Same-size edits require content comparison, independent of file timestamp resolution.
	documents["crew"]["crew"][0]["hp"] = 101
	db.sources = _sources(documents)
	assert_true(db.reload_if_changed())
	assert_eq(db.get_record("crew_dummy_01")["hp"], 101)
	assert_eq(events.size(), 2)
	assert_true(db.reload())
	assert_eq(events.size(), 3)
	db.free()


func test_autoload_failure_signal_and_recovery() -> void:
	var db := MemoryDataDB.new()
	var documents: Dictionary = _documents()
	db.sources = _sources(documents)
	assert_true(db.reload())
	var failures_seen: Array = []
	db.reload_failed.connect(func(errors: Array[String]) -> void: failures_seen.append(errors))
	db.sources.erase("crew.json")
	# Expected DataDB push_error diagnostics accompany the failure signal.
	assert_true(not db.reload_if_changed())
	assert_eq(failures_seen.size(), 1)
	assert_true(db.is_loaded())
	assert_true(db.has_record("crew_dummy_01"))
	assert_true(not db.get_errors().is_empty())
	assert_true(not db.reload_if_changed(), "unchanged invalid files should not emit repeatedly")
	assert_eq(failures_seen.size(), 1)
	db.sources = _sources(documents)
	assert_true(db.reload_if_changed())
	assert_true(db.get_errors().is_empty())
	db.free()


func test_effect_tables_validate_units_and_cap_order() -> void:
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources(_documents())), str(catalog.get_errors()))
	assert_eq(catalog.get_record("fxset_default")["caps_enabled"], false)
	assert_eq(catalog.get_record("fxkey_move")["cap_min"], -20)
	var documents: Dictionary = _documents()
	documents["effects"]["effect_keys"][0]["unit"] = "percent"
	_assert_rejected(documents, "unit: expected effect_unit")
	documents = _documents()
	documents["effects"]["effect_keys"][0]["cap_max"] = -30
	_assert_rejected(documents, "cap_min exceeds cap_max")
	documents = _documents()
	documents["effects"]["effect_settings"][0].erase("caps_enabled")
	_assert_rejected(documents, "caps_enabled: missing required field")
