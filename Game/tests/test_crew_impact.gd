extends TestCase

const Model = preload("res://systems/crew/locomotion_model.gd")
const Gait = Model.Gait
const State = CrewImpactModel.State

var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
	"res://data/crew_locomotion.json")).crew_locomotion[0]
var settings: Dictionary = config.impact


func test_ground_friction_adds_drift_to_run_and_stops_without_reversing() -> void:
	for hz: int in [30, 60, 144]:
		var model := Model.new(config)
		model.step(Vector3.FORWARD, Gait.RUN, 1.0)
		var kick: float = settings.control_loss_mps
		model.impact.apply_knockback(Vector3.RIGHT * kick, &"shove")
		var initial: Vector3 = Vector3.FORWARD * config.run.max_speed_mps + Vector3.RIGHT * kick
		assert_true(model.velocity.is_equal_approx(initial))
		var total := Vector3.ZERO
		var previous: float = kick
		for i: int in hz:
			model.step(Vector3.FORWARD, Gait.RUN, 1.0 / hz)
			total += model.displacement
			var remaining: float = model.impact.velocity.x
			assert_true(remaining >= 0.0 and remaining <= previous)
			previous = remaining
		assert_true(absf(total.x - kick * kick / (2.0 * settings.friction_mps2)) < 0.001)
		assert_true(is_equal_approx(total.z, -config.run.max_speed_mps))
		assert_eq(model.impact.velocity, Vector3.ZERO)


func test_airborne_pushes_stack_and_have_a_cap() -> void:
	var model := Model.new(config)
	var kick: Vector3 = Vector3.LEFT * settings.max_push_mps * 0.75
	model.impact.apply_knockback(kick, &"first")
	model.impact.apply_knockback(kick, &"second")
	model.step(Vector3.ZERO, Gait.IDLE, 0.5, Vector3.UP, false)
	assert_eq(model.impact.source, &"second")
	assert_eq(model.impact.velocity, Vector3.LEFT * settings.max_push_mps)
	assert_eq(model.ground_speed, 0.0)
	model.step(Vector3.ZERO, Gait.IDLE, 0.1)
	assert_true(is_equal_approx(model.impact.velocity.length(), settings.max_push_mps - settings.friction_mps2 * 0.1))


func test_control_returns_progressively_for_drive_and_steering() -> void:
	var model := Model.new(config)
	var kick: Vector3 = Vector3.RIGHT * settings.control_loss_mps
	model.impact.apply_knockback(kick, &"blast")
	assert_eq(model.impact.control, 0.0)
	var quarter: float = settings.recovery_s / 4.0
	var previous: float = 0.0
	var gain: float = 0.0
	for i: int in 4:
		model.step(Vector3(-1, 0, -1), Gait.RUN, quarter)
		assert_true(is_equal_approx(model.impact.control, smoothstep(0.0, 1.0, (i + 1) / 4.0)))
		assert_true(model.speed - previous > gain, "acceleration grows as control returns")
		assert_true(absf(model.yaw_rate) <= model.turn_limit(model.speed) * model.impact.control + 0.05)
		gain = model.speed - previous
		previous = model.speed
	assert_true(model.yaw > 0.0 and is_equal_approx(model.impact.control, 1.0))
	model.impact.apply_knockback(kick * 0.1, &"bump")
	assert_true(model.impact.control > 0.9, "soft bump")


func test_hit_spring_returns_to_animation_without_overshoot() -> void:
	var duration: float = config.ragdoll.hit_duration_s
	for damping: float in [0.0, config.ragdoll.angular_damp]:
		var previous: float = CrewImpactModel.hit_weight(0.0, duration, damping)
		assert_eq(previous, 1.0)
		for frame: int in range(1, 61):
			var weight: float = CrewImpactModel.hit_weight(duration * frame / 60.0, duration, damping)
			assert_true(weight <= previous and weight >= 0.0)
			previous = weight
		assert_true(is_zero_approx(previous))


func test_blast_linear_falloff_and_center() -> void:
	var peak: float = config.demo.blast_impulse_ns
	var radius: float = config.demo.blast_radius_m
	assert_eq(CrewImpactModel.blast_impulse(Vector3.ZERO, radius, peak), Vector3.UP * peak)
	assert_eq(CrewImpactModel.blast_impulse(Vector3.LEFT * radius * 0.5, radius, peak), Vector3.LEFT * peak * 0.5)
	assert_eq(CrewImpactModel.blast_impulse(Vector3.UP * radius, radius, peak), Vector3.ZERO)
	assert_eq(CrewImpactModel.blast_impulse(Vector3.UP * radius * 2, radius, peak), Vector3.ZERO)
	assert_eq(CrewImpactModel.blast_impulse(Vector3.ZERO, 0.0, peak), Vector3.ZERO)


func test_stumble_uses_normal_speed_locks_input_and_releases_once() -> void:
	var model := Model.new(config)
	model.step(Vector3.FORWARD, Gait.RUN, 1.0)
	var before: float = model.speed
	model.hit_wall(Vector3(12, 0, -settings.stumble_mps + 0.01), Vector3.BACK)
	assert_eq(model.impact.state, State.FREE)
	assert_eq(model.speed, before)
	model.hit_wall(Vector3(12, 0, -settings.stumble_mps - 0.01), Vector3.BACK)
	assert_eq(model.events.back().type, &"crew_stumbled")
	assert_eq(model.impact.state, State.STUMBLE)
	assert_true(is_equal_approx(model.speed, before * settings.stumble_retention))
	model.step(Vector3.RIGHT, Gait.SPRINT, settings.stumble_s * 0.5)
	assert_eq(model.yaw, 0.0)
	assert_eq(model.impact.control, 0.0)
	assert_true(is_equal_approx(model.impact.tilt.x, deg_to_rad(settings.pitch_deg)))
	var count: int = model.events.size()
	model.hit_wall(Vector3.FORWARD * before, Vector3.BACK)
	assert_eq(model.events.size(), count, "no repeated stumble")
	model.step(Vector3.FORWARD, Gait.SPRINT, settings.stumble_s * 0.5 + settings.recovery_s)
	assert_eq(model.impact.state, State.FREE)
	assert_true(model.speed > 0.0 and is_equal_approx(model.impact.control, 1.0))
	assert_eq(model.impact.tilt, Vector2.ZERO)


func test_knockdown_supersedes_stumble_and_blocks_retrigger() -> void:
	var model := Model.new(config)
	model.step(Vector3.FORWARD, Gait.SPRINT, 1.0)
	model.hit_wall(Vector3.LEFT * (settings.knockdown_mps - 0.01), Vector3.RIGHT)
	model.step(Vector3.FORWARD, Gait.SPRINT, settings.stumble_s * 0.25)
	assert_true(model.impact.tilt.y > 0.0)
	model.hit_wall(Vector3.FORWARD * config.sprint.max_speed_mps, Vector3.BACK)
	assert_eq(model.events.back().type, &"crew_knocked_down")
	assert_eq(model.impact.state, State.KNOCKDOWN)
	assert_eq(model.speed, 0.0)
	model.step(Vector3.BACK, Gait.RUN, settings.knockdown_s * 0.9)
	var count: int = model.events.size()
	model.hit_wall(Vector3.FORWARD * config.sprint.max_speed_mps, Vector3.BACK)
	assert_eq(model.events.size(), count, "no repeated knockdown")
	assert_eq(model.velocity, Vector3.ZERO)
	assert_eq(model.yaw, 0.0)


func test_wall_removes_inward_push_only() -> void:
	var model := Model.new(config)
	model.impact.apply_knockback(Vector3(1, 0, -1), &"shove")
	model.hit_wall(model.velocity, Vector3.BACK)
	assert_eq(model.impact.velocity, Vector3.RIGHT)
	model.hit_wall(model.velocity, Vector3.RIGHT)
	assert_eq(model.impact.velocity, Vector3.RIGHT)


func test_transfer_relative_normal_mass_ratio_soft_crew_and_cap() -> void:
	var impact: CrewImpactModel = Model.new(config).impact
	var mass: float = settings.mass_kg
	var incoming := Vector3(5, 0, 12)
	var own := Vector3.RIGHT
	assert_eq(impact.transfer(incoming, own, Vector3.RIGHT, mass, false), Vector3.RIGHT * 2)
	assert_eq(impact.transfer(incoming, own, Vector3.RIGHT, mass * 3, false), Vector3.RIGHT * 3)
	assert_eq(impact.transfer(incoming, own, Vector3.RIGHT, mass, true), Vector3.RIGHT * 2 * settings.crew_transfer)
	assert_eq(impact.transfer(incoming, own * 6, Vector3.RIGHT, mass, false), Vector3.ZERO)
	assert_eq(impact.transfer(incoming, own, Vector3.LEFT, mass, false), Vector3.ZERO)
	assert_eq(impact.transfer(incoming * 100, own, Vector3.RIGHT, mass, false), Vector3.RIGHT * settings.max_push_mps)


func test_effect_conditions_stack_for_acceleration_and_speed() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/effects.json"))
	var engine := EffectEngine.new()
	engine.configure(data.effect_settings[0], data.effect_keys)
	var model := Model.new(config)
	assert_true(engine.add_source("crew_test", "conditions", "innate", model.condition_effects()).is_empty())
	for surface: String in ["rubble", "water"]:
		engine.set_context("crew_test", {"states": ["injured", "loaded"], "location_tags": [surface]})
		model = Model.new(config)
		model.update_effects(engine, "crew_test")
		var scale := Vector2.ONE
		for tag: String in ["injured", "loaded", surface]:
			var row: Dictionary = config.conditions[tag]
			scale += Vector2(row.move, row.crew_accel) / 100.0
		model.step(Vector3.FORWARD, Gait.RUN, 0.1)
		assert_true(is_equal_approx(model.speed, config.run.accel_mps2 * 0.1 * scale.y))
		model.step(Vector3.FORWARD, Gait.RUN, 2.0)
		assert_true(is_equal_approx(model.speed, config.run.max_speed_mps * scale.x))
	engine.set_context("crew_test", {"states": [], "location_tags": []})
	model.update_effects(engine, "crew_test")
	model.step(Vector3.FORWARD, Gait.RUN, 2.0)
	assert_true(is_equal_approx(model.speed, config.run.max_speed_mps))


func test_schema_rejects_inverted_thresholds_and_impossible_capsules() -> void:
	var sources: Dictionary = {}
	for table: String in DataSchema.VERSIONS:
		sources[table + ".json"] = FileAccess.get_file_as_string("res://data/" + table + ".json")
	var data: Dictionary = JSON.parse_string(sources["crew_locomotion.json"])
	var row: Dictionary = data.crew_locomotion[0]
	row.impact.knockdown_mps = row.impact.stumble_mps
	row.ragdoll.parts.Head.height_m = row.ragdoll.parts.Head.radius_m
	row.impact.recovery_s = 0.0
	sources["crew_locomotion.json"] = JSON.stringify(data)
	var catalog := DataCatalog.new()
	assert_true(not catalog.load_sources(sources))
	var errors: String = "\n".join(catalog.get_errors())
	for field: String in ["knockdown_mps", "Head", "recovery_s"]:
		assert_true(errors.contains(field))
