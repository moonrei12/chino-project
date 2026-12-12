extends TestCase

const Model = preload("res://systems/crew/locomotion_model.gd")
const Gait = Model.Gait
const DT: float = 1.0 / 60.0

var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
	"res://data/crew_locomotion.json")).crew_locomotion[0]


func _cruise(gait: Gait) -> CrewLocomotionModel:
	var model := Model.new(config)
	model.step(Vector3.FORWARD, gait, 2.0)
	return model


func _types(model: CrewLocomotionModel) -> Array:
	return model.events.map(func(event: Dictionary) -> StringName: return event.type)


func test_accel_decel_and_stop_distance() -> void:
	for gait: Gait in [Gait.WALK, Gait.RUN, Gait.SPRINT]:
		var row: Dictionary = config[Model.CLIPS[gait]]
		var model := Model.new(config)
		for i: int in 90:
			var before: float = model.speed
			model.step(Vector3.FORWARD, gait, DT)
			assert_true(model.speed >= before and model.speed - before <= row.accel_mps2 * DT + 1e-5)
		assert_true(is_equal_approx(model.speed, row.max_speed_mps))
		var expected: float = model.speed * model.speed / (2.0 * row.decel_mps2)
		assert_true(is_equal_approx(model.stopping_distance(), expected))
		var distance: float = 0.0
		var stops: int = 0
		for i: int in 90:
			var before: float = model.speed
			model.step(Vector3.ZERO, Gait.RUN, DT)
			assert_true(model.speed <= before and before - model.speed <= row.decel_mps2 * DT + 1e-5)
			distance -= model.displacement.z
			stops += _types(model).count(&"stopped")
		assert_eq(model.speed, 0.0)
		assert_eq(stops, 1)
		assert_true(absf(distance - expected) < 0.001, "v² / 2a")
		assert_eq(model.weights, Vector4(1, 0, 0, 0))


func test_turn_rate_caps_and_shortest_arc() -> void:
	var previous: float = INF
	for gait: Gait in [Gait.WALK, Gait.RUN, Gait.SPRINT]:
		var model := _cruise(gait)
		var limit: float = deg_to_rad(config[Model.CLIPS[gait]].turn_rate_dps)
		var peak: float = 0.0
		for i: int in 90:
			var before: float = model.yaw
			model.step(Vector3.LEFT, gait, DT)
			assert_true(absf(angle_difference(before, model.yaw)) <= limit * DT + 1e-5)
			peak = maxf(peak, absf(model.yaw_rate))
		assert_true(is_equal_approx(peak, limit) and peak < previous)
		assert_true(model.velocity.normalized().is_equal_approx(Vector3.LEFT))
		previous = peak
	var turn := Model.new(config, deg_to_rad(179.0))
	turn.step(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-179.0)), Gait.RUN, DT)
	assert_true(turn.yaw_rate > 0.0 and turn.phase == Model.Phase.MOVE)


func test_sprint_reverse_brakes_plants_and_restarts_once() -> void:
	var model := _cruise(Gait.SPRINT)
	var before: float = model.speed
	model.step(Vector3.BACK, Gait.SPRINT, DT)
	assert_eq(_types(model), [&"sharp_turn"])
	assert_true(model.speed < before and model.velocity.z < 0.0 and model.phase == Model.Phase.BRAKE)
	var history: Array = []
	for i: int in 140:
		model.step(Vector3.BACK, Gait.SPRINT, DT)
		history.append_array(_types(model))
		if model.phase == Model.Phase.PIVOT:
			assert_eq(model.velocity, Vector3.ZERO)
		if model.velocity.z > 0.0:
			assert_true(history.has(&"pivot"))
	assert_eq(history, [&"gait_changed", &"sprint_stopped", &"pivot", &"gait_changed", &"sprint_started"])
	assert_true(model.velocity.z > 0 and is_equal_approx(model.speed, config.sprint.max_speed_mps))


func test_stationary_turn_and_interrupted_brake() -> void:
	var model := Model.new(config)
	model.step(Vector3.BACK, Gait.WALK, DT)
	assert_eq(_types(model), [&"pivot"])
	assert_eq(model.displacement, Vector3.ZERO)
	assert_true(absf(model.yaw) < PI and model.yaw_rate != 0.0)
	model = _cruise(Gait.RUN)
	model.step(Vector3.BACK, Gait.RUN, DT)
	model.step(Vector3.FORWARD, Gait.RUN, DT)
	assert_eq(model.phase, Model.Phase.MOVE)
	assert_true(model.events.is_empty())


func test_lean_sign_magnitude_and_recovery() -> void:
	for side: float in [-1.0, 1.0]:
		# 한쪽은 상한에 도달하고 다른 쪽은 atan(vω/g) 크기까지 확인한다.
		if side > 0.0:
			config.lean.side_gain *= 0.5
		var model := Model.new(config)
		model.step(Vector3.FORWARD, Gait.SPRINT, 0.25)
		assert_true(model.lean_forward > 0.0)
		model.step(Vector3.FORWARD, Gait.SPRINT, 1.0)
		model.step(Vector3.LEFT * side, Gait.SPRINT, 0.5)
		var expected: float = atan(model.speed * model.yaw_rate / config.gravity_mps2) * config.lean.side_gain
		var limit: float = deg_to_rad(config.lean.side_limit_deg)
		assert_true(side * model.lean_side > 0.0 and absf(model.lean_side) <= limit)
		assert_true(absf(model.lean_side - clampf(expected, -limit, limit)) < 0.001)
		model.step(Vector3.ZERO, Gait.IDLE, 0.25)
		assert_true(model.lean_forward < 0.0)
		model.step(Vector3.ZERO, Gait.IDLE, 1.5)
		assert_true(absf(model.lean_forward) < 0.001 and absf(model.lean_side) < 0.001)


func _path(hz: int) -> Array[Vector3]:
	var model := Model.new(config)
	var pos := Vector3.ZERO
	var samples: Array[Vector3] = []
	for direction: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.LEFT, Vector3.ZERO]:
		for frame: int in hz:
			model.step(direction, Gait.SPRINT, 1.0 / hz)
			pos += model.displacement
			if (frame + 1) % (hz / 6) == 0:
				samples.append(pos)
	return samples


func test_path_at_30_60_144_hz() -> void:
	var reference: Array[Vector3] = _path(60)
	assert_eq(_path(60), reference)
	for hz: int in [30, 144]:
		var path: Array[Vector3] = _path(hz)
		assert_eq(path.size(), reference.size())
		for i: int in path.size():
			assert_true(path[i].distance_to(reference[i]) < 0.03, "%d Hz sample %d: %s vs %s" % [hz, i, path[i], reference[i]])


func test_stride_and_slope() -> void:
	var model := _cruise(Gait.RUN)
	assert_true(is_equal_approx(model.playback_speed, model.speed / config.run.clip_speed_mps))
	model.match_ground_speed(0.5 * (config.walk.max_speed_mps + config.run.max_speed_mps))
	assert_true(model.weights.is_equal_approx(Vector4(0, 0.5, 0.5, 0)))
	model.match_ground_speed(0.0)
	assert_eq(model.playback_speed, 1.0)
	var flat: float = model.speed
	var slope: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, 0.3)
	model.step(Vector3.FORWARD, Gait.RUN, 1.0, slope)
	assert_true(model.speed < flat)
	model.step(Vector3.FORWARD, Gait.RUN, 1.0, slope.rotated(Vector3.UP, PI))
	assert_true(model.speed > flat)


func test_effects_modify_sprint_accel_and_steering() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/effects.json"))
	var engine := EffectEngine.new()
	engine.configure(data.effect_settings[0], data.effect_keys)
	assert_true(engine.add_source("crew_test", "load", "item", [
		{"id": "heavy", "kind": "modifier", "key": "move", "subtype": "sprint", "value": -30},
		{"id": "slow", "kind": "modifier", "key": "crew_accel", "value": -20},
		{"id": "turn", "kind": "modifier", "key": "crew_turn_rate", "value": -40},
	]).is_empty())
	var model := Model.new(config)
	var limit: float = model.turn_limit(0.0)
	model.update_effects(engine, "crew_test")
	model.step(Vector3.FORWARD, Gait.SPRINT, DT)
	assert_true(is_equal_approx(model.speed, config.sprint.accel_mps2 * DT * 0.8))
	assert_true(is_equal_approx(model.turn_limit(0.0), limit * 0.6))
	model.step(Vector3.FORWARD, Gait.SPRINT, 2.0)
	assert_true(is_equal_approx(model.speed, config.sprint.max_speed_mps * 0.7))
	model.step(Vector3.FORWARD, Gait.RUN, 2.0)
	assert_true(is_equal_approx(model.speed, config.run.max_speed_mps))


func test_data_rejects_overlapping_blend_points_and_broken_chain() -> void:
	var sources: Dictionary = {}
	for table: String in DataSchema.VERSIONS:
		sources[table + ".json"] = FileAccess.get_file_as_string("res://data/" + table + ".json")
	var data: Dictionary = JSON.parse_string(sources["crew_locomotion.json"])
	var row: Dictionary = data.crew_locomotion[0]
	row.walk.max_speed_mps = row.run.max_speed_mps
	row.ponytail.joints.clear()
	sources["crew_locomotion.json"] = JSON.stringify(data)
	var catalog := DataCatalog.new()
	assert_true(not catalog.load_sources(sources))
	var errors: String = "\n".join(catalog.get_errors())
	assert_true(errors.contains("max_speed_mps") and errors.contains("ponytail.joints"))
