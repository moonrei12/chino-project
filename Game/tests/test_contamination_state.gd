extends TestCase

const SERVICE:= preload("res://systems/vfx/contamination_service.gd")
const EVENT_NODE:= preload("res://systems/core/game_events.gd")


func _sources() -> Dictionary:
	var sources: Dictionary = {}
	for table: String in DataSchema.VERSIONS:
		var filename: String = table + ".json"
		sources[filename] = FileAccess.get_file_as_string("res://data/" + filename)
	return sources


func _catalog() -> DataCatalog:
	var catalog := DataCatalog.new()
	assert_true(catalog.load_sources(_sources()), str(catalog.get_errors()))
	return catalog


func _state(catalog: DataCatalog) -> ContaminationState:
	return ContaminationState.new(catalog.get_record("cont_settings_default"), catalog.get_records("contaminants"))


func test_json_validates_kinds_shader_capacity_finish_and_effect_keys() -> void:
	var catalog: DataCatalog = _catalog()
	assert_eq(catalog.get_records("contaminants").size(), ContaminationState.KINDS.size())
	var sources: Dictionary = _sources()
	var doc: Dictionary = JSON.parse_string(sources["contamination.json"])
	doc["contamination_settings"][0]["max_splats"] = ContaminationState.SPLAT_CAPACITY + 1
	doc["contaminants"][0]["effects"][0]["key"] = "typo"
	doc["contaminants"][0]["wet"]["color"] = "red"
	doc["contaminants"][0]["dry"]["roughness"] = -0.4
	doc["contaminants"].pop_back()
	sources["contamination.json"] = JSON.stringify(doc)
	assert_true(not catalog.load_sources(sources))
	for diagnostic: String in ["splat_count", "effect_key", "rgb_hex", "roughness", "missing cont_dust"]:
		assert_true("\n".join(catalog.get_errors()).contains(diagnostic), diagnostic)
	assert_true(catalog.has_record("cont_dust"), "failed reload kept the valid data")


func test_surface_profile_validation_rejects_invalid_scales_and_ratios() -> void:
	var catalog: DataCatalog = _catalog()
	var sources: Dictionary = _sources()
	var doc: Dictionary = JSON.parse_string(sources["contamination.json"])
	var settings: Dictionary = doc["contamination_settings"][0]
	settings["tank"]["blotch_scale_m"] = 0.0
	settings["crew"]["droplet_scale_m"] = -0.1
	settings["tank"]["streak_width_m"] = 0.0
	settings["crew"].erase("streak_length_m")
	settings["tank"]["spray_threshold"] = 1.1
	settings["crew"]["streak_threshold"] = -0.1
	settings["tank_deposit_height"] = 0.0
	settings["tank_spray_span"] = 0.0
	settings["tank_track_center"] = 0.0
	settings["tank_fan_strength"] = 1.5
	settings["relief_m"] = -0.1
	sources["contamination.json"] = JSON.stringify(doc)
	assert_true(not catalog.load_sources(sources))
	var errors: String = "\n".join(catalog.get_errors())
	for key: String in ["tank.blotch_scale_m", "crew.droplet_scale_m", "tank.streak_width_m",
			"crew.streak_length_m", "tank.spray_threshold", "crew.streak_threshold", "tank_deposit_height",
			"tank_spray_span", "tank_track_center", "tank_fan_strength", "relief_m"]:
		assert_true(errors.contains(key), key)


func test_surface_params_select_metric_profile_and_follow_reload() -> void:
	var catalog: DataCatalog = _catalog()
	var state: ContaminationState = _state(catalog)
	var crew: Dictionary = state.surface_params("crew_arthur_bell")
	var tank: Dictionary = state.surface_params("tank_tiger")
	assert_true(tank["is_tank"] and not crew["is_tank"])
	for key: String in ["blotch_scale_m", "droplet_scale_m", "streak_width_m", "streak_length_m",
			"spray_threshold", "streak_threshold"]:
		assert_eq(tank[key], state.settings["tank"][key])
		assert_eq(crew[key], state.settings["crew"][key])
	var settings: Dictionary = catalog.get_record("cont_settings_default")
	settings["tank"]["blotch_scale_m"] = 0.82
	settings["tank_deposit_height"] = 0.21
	state.configure(settings, catalog.get_records("contaminants"))
	var updated: Dictionary = state.surface_params("tank_other")
	assert_eq(updated["blotch_scale_m"], 0.82)
	assert_eq(updated["tank_deposit_height"], 0.21)
	assert_eq(state.surface_params("crew_other")["blotch_scale_m"], crew["blotch_scale_m"])


func test_add_caps_coverage_wetness_and_height() -> void:
	var state: ContaminationState = _state(_catalog())
	state.add("mud", 0.2)
	var height: float = state.fill_height["mud"]
	assert_true(height > 0.0)
	state.add("mud", 0.25)
	assert_true(is_equal_approx(state.coverage["mud"], 0.45))
	assert_true(state.fill_height["mud"] > height)
	state.add("mud", 4.0)
	assert_eq(state.coverage["mud"], state.kinds["mud"]["max_coverage"])
	assert_eq(state.wetness["mud"], 1.0)
	assert_eq(state.fill_height["mud"], state.kinds["mud"]["fill_height"])
	state.add("sewage", 0.5, {"fill_height": 3.0})
	assert_eq(state.fill_height["sewage"], 1.0)
	state.add("dust", 0.6)
	assert_eq(state.wetness["dust"], 0.0)
	assert_eq(state.coverage["blood"], 0.0)


func test_drying_preserves_residue_but_evaporates_water() -> void:
	var state: ContaminationState = _state(_catalog())
	state.add("water", 1.0)
	state.add_splat("water", Vector3.UP, 0.2, 0.3)
	state.add_splat("blood", Vector3.ZERO, 0.35, 0.9)
	state.add("mud", 1.0)
	state.advance(2.0)
	assert_true(is_equal_approx(state.wetness["mud"], 1.0 - 2.0 * state.kinds["mud"]["dry_per_s"]))
	state.advance(1000.0)
	assert_eq(state.wetness["blood"], 0.0)
	assert_eq(state.coverage["blood"], 0.9)
	assert_eq(state.coverage["mud"], 1.0)
	assert_eq(state.coverage["water"], 0.0)
	assert_eq(state.fill_height["water"], 0.0)
	assert_eq(state.splats.size(), 1)
	state.clear()
	state.add("water", 1.0, {"wetness": 0.0})
	assert_true(state.is_clean(), "evaporated water never leaves an invisible coating")


func test_rinsing_and_washing_reduce_layers_and_local_spots() -> void:
	var state: ContaminationState = _state(_catalog())
	state.add("sewage", 1.0)
	state.add("water", 0.4)
	assert_true(state.coverage["sewage"] < 1.0)
	state.add_splat("blood", Vector3.ONE, 0.25, 0.8)
	state.wash(0.3)
	assert_true(is_equal_approx(state.splats[0]["strength"], 0.8 - 0.3 * state.kinds["blood"]["wash_efficiency"]))
	assert_true(state.wetness["water"] > 0.4)
	state.wash(2.0)
	assert_eq(state.splats.size(), 0)
	assert_eq(state.coverage["sewage"], 0.0)
	assert_eq(state.wetness["blood"], 0.0)
	assert_eq(state.wetness["water"], 1.0)


func test_weakest_replacement_and_local_shader_payload() -> void:
	var catalog: DataCatalog = _catalog()
	var config: Dictionary = catalog.get_record("cont_settings_default")
	config["max_splats"] = 2
	var state := ContaminationState.new(config, catalog.get_records("contaminants"))
	state.add_splat("blood", Vector3.UP, 0.5, 0.9)
	state.add_splat("sewage", Vector3.ONE, 0.3, 0.2)
	state.add_splat("mud", Vector3.RIGHT, 0.25, 0.5)
	assert_eq(state.splats.size(), 2)
	assert_eq(state.splats[0]["kind"], "blood")
	assert_eq(state.coverage["sewage"], 0.0)
	assert_eq(state.wetness["sewage"], 0.0)
	assert_eq(state.coverage["mud"], 0.5)
	var params: Dictionary = state.to_shader_params()
	assert_eq(params["splat_count"], 2)
	assert_eq(params["splat_spheres"][1], Vector4(1.0, 0.0, 0.0, 0.25))
	assert_eq(params["splat_info"][1].x, float(ContaminationState.KINDS.find("mud")))
	assert_eq(params["layers"][0].x, 0.0, "no global blood coating")
	assert_eq(params["splat_spheres"].size(), ContaminationState.SPLAT_CAPACITY)


func test_invalid_inputs_do_not_damage_state() -> void:
	var state: ContaminationState = _state(_catalog())
	state.add("mud", 0.2)
	state.add("unknown", 1.0)
	state.add("blood", NAN)
	state.add("sewage", -1.0)
	state.add_splat("blood", Vector3.ZERO, -1.0, 1.0)
	state.add_splat("mud", Vector3.INF, 1.0, 0.9)
	state.advance(-1.0)
	state.wash(INF)
	assert_eq(state.coverage["mud"], 0.2)
	assert_eq(state.wetness["mud"], 0.2)
	assert_eq(state.coverage["blood"], 0.0)
	assert_true(state.splats.is_empty())


func test_events_route_to_one_state_and_synchronize_crew_effects() -> void:
	var catalog: DataCatalog = _catalog()
	var state: ContaminationState = _state(catalog)
	var events := EVENT_NODE.new()
	var service := SERVICE.new()
	var engine := EffectEngine.new()
	engine.configure(catalog.get_record("fxset_default"), catalog.get_records("effect_keys"))
	service.bind(events, engine)
	var id: String = "crew_arthur_bell"
	assert_true(service.register_target(id, state))
	assert_true(not service.register_target(id, _state(catalog)))
	assert_true(events.emit_event(&"contaminated", {"target_id": "crew_other", "kind": "blood", "amount": 1.0}))
	assert_eq(state.coverage["blood"], 0.0)
	var level: float = state.kinds["blood"]["threshold"]
	assert_true(events.emit_event(&"contaminated", {"target_id": id, "kind": "blood", "amount": level,
		"local_pos": Vector3.UP, "radius": 0.25}))
	assert_eq(state.splats.size(), 1)
	assert_eq(state.splats[0]["local_pos"], Vector3.UP)
	assert_eq(state.splats[0]["radius"], 0.25)
	assert_true(engine.has_source(id, "contam_blood"))
	assert_eq(engine.breakdown(id, "morale")["innate"], state.kinds["blood"]["effects"][0]["value"])
	state.advance(1000.0)
	assert_true(engine.has_source(id, "contam_blood"))
	assert_true(events.emit_event(&"washed", {"target_id": id, "amount": 0.1}))
	assert_true(not engine.has_source(id, "contam_blood"))
	assert_true(state.wetness["water"] > 0.0)
	state.add("sewage", 0.8)
	assert_true(engine.modifier(id, "persuade") < 0.0)
	state.add("mud", 1.0)
	assert_true(not engine.has_source(id, "contam_mud"))
	service.unregister_target(id, state)
	assert_true(not engine.has_source(id, "contam_sewage"))
	assert_eq(service.state_for(id), null)
	events.free()
	service.free()


func test_tank_threshold_and_new_run_clear_only_contamination() -> void:
	var catalog: DataCatalog = _catalog()
	var events := EVENT_NODE.new()
	var service := SERVICE.new()
	var engine := EffectEngine.new()
	engine.configure(catalog.get_record("fxset_default"), catalog.get_records("effect_keys"))
	service.bind(events, engine)
	var id: String = "tank_tiger"
	var state: ContaminationState = _state(catalog)
	service.register_target(id, state)
	engine.add_source(id, "other", "innate", [])
	state.add("blood", 1.0)
	assert_true(not engine.has_source(id, "contam_blood"))
	state.add("mud", 0.1)
	assert_true(not engine.has_source(id, "contam_mud"))
	state.add("mud", 1.0)
	assert_true(engine.modifier(id, "noise") < 0.0)
	events.emit_event(&"run_started", {"seed": 123})
	assert_eq(state.coverage["mud"], 0.0)
	assert_true(not engine.has_source(id, "contam_mud"))
	assert_true(engine.has_source(id, "other"))
	service.unregister_target(id, state)
	service.free()
	events.free()


func test_live_config_reduces_overflow_and_retains_valid_spots() -> void:
	var catalog: DataCatalog = _catalog()
	var state: ContaminationState = _state(catalog)
	assert_true(state.is_clean())
	state.add("dust", 0.25, {"wetness": 0.5})
	assert_true(state.is_drying())
	assert_eq(state.wetness["dust"], 0.5)
	state.add("blood", 0.4, {"local_pos": Vector3.UP})
	state.add("blood", 0.9, {"local_pos": Vector3.RIGHT})
	var settings: Dictionary = catalog.get_record("cont_settings_default")
	var kinds: Array[Dictionary] = catalog.get_records("contaminants")
	settings["max_splats"] = 1
	for spec: Dictionary in kinds:
		if spec["id"] == "cont_blood":
			spec["max_coverage"] = 0.65
	state.configure(settings, kinds)
	assert_eq(state.splats.size(), 1)
	assert_eq(state.splats[0]["local_pos"], Vector3.RIGHT)
	assert_eq(state.splats[0]["radius"], state.kinds["blood"]["splat_radius_m"])
	assert_eq(state.splats[0]["strength"], 0.65)
	state.advance(1000.0)
	assert_true(not state.is_drying())
	assert_true(not state.is_clean())
	state.clear()
	assert_true(state.is_clean())
