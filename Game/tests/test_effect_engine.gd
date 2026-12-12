extends TestCase

## effects.json을 그대로 쓰되 caps_enabled만 바꿔 본다.
func _engine(caps: bool = false, bus: GameEventBus = null) -> EffectEngine:
	var file := FileAccess.open("res://data/effects.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	var settings: Dictionary = data["effect_settings"][0].duplicate()
	settings["caps_enabled"] = caps
	var engine := EffectEngine.new()
	engine.configure(settings, data["effect_keys"])
	if bus != null:
		engine.connect_bus(bus)
	return engine


func _add(engine: EffectEngine, owner: String, source: String, origin: String, effects: Array) -> void:
	var errors: Array[String] = engine.add_source(owner, source, origin, effects)
	assert_eq(errors, [] as Array[String], source)


func test_data_file_defaults_caps_off_and_keeps_cap_table() -> void:
	var file := FileAccess.open("res://data/effects.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	assert_eq(data["effect_settings"][0]["caps_enabled"], false, "밸런스 테스트 동안 상한 해제")
	var engine := _engine()
	assert_true(not engine.caps_enabled())
	for key: String in ["fuel_use", "repair_speed", "part_use", "breakdown", "heal", "med_effect", "damage",
			"accuracy", "crit", "reload", "move", "action_speed", "sight", "noise", "carry", "search_yield",
			"trade_price", "persuade", "morale_resist", "xp"]:
		assert_true(engine.has_key(key), "상한 표 키 " + key)


func test_same_key_adds_and_caps_only_when_enabled() -> void:
	# 기획서 예: 캘럼 정비 90(+12%) + 정비공 +25% = +37%, 상한 +30%
	for caps: bool in [false, true]:
		var engine := _engine(caps)
		_add(engine, "crew_callum", "stat_mechanic", "innate", [{"id": "repair", "kind": "modifier", "key": "repair_speed", "value": 12}])
		_add(engine, "crew_callum", "trait_mechanic", "innate", [{"id": "repair", "kind": "modifier", "key": "repair_speed", "value": 25}])
		var b: Dictionary = engine.breakdown("crew_callum", "repair_speed")
		assert_eq(b["raw"], 37.0)
		assert_eq(b["total"], 30.0 if caps else 37.0, "caps=%s" % caps)
		assert_eq(b["capped"], caps)
		assert_true(is_equal_approx(engine.apply("crew_callum", "repair_speed", 10.0), 13.0 if caps else 13.7))


func test_points_unit_and_two_sided_cap() -> void:
	var engine := _engine(true)
	_add(engine, "crew_a", "t", "innate", [{"id": "p", "kind": "modifier", "key": "persuade", "value": -35}])
	assert_eq(engine.modifier("crew_a", "persuade"), -20.0)
	assert_eq(engine.apply("crew_a", "persuade", 50.0), 30.0, "점수 단위는 더한다")


func test_innate_and_item_shown_separately_and_item_stat_cap() -> void:
	for caps: bool in [false, true]:
		var engine := _engine(caps)
		_add(engine, "crew_a", "trait", "innate", [{"id": "a", "kind": "modifier", "key": "stat_aim", "value": 3}])
		_add(engine, "crew_a", "eqp_scope", "item", [{"id": "a", "kind": "modifier", "key": "stat_aim", "value": 10}])
		_add(engine, "crew_a", "eqp_gloves_shoot", "item", [{"id": "a", "kind": "modifier", "key": "stat_aim", "value": 10}])
		var b: Dictionary = engine.breakdown("crew_a", "stat_aim")
		assert_eq(b["innate"], 3.0)
		assert_eq(b["item"], 20.0)
		assert_eq(b["total"], 18.0 if caps else 23.0, "장비 능력치 +15 상한 caps=%s" % caps)
		engine.remove_source("crew_a", "eqp_scope")
		assert_eq(engine.modifier("crew_a", "stat_aim"), 13.0, "잃으면 사라짐")


func test_seat_and_location_conditions() -> void:
	var engine := _engine()
	engine.add_owner("crew_daniel", {"seat": "crew_role_driver"})
	_add(engine, "crew_daniel", "trait_fuel", "innate", [{"id": "road", "kind": "modifier", "key": "fuel_use", "value": -15,
		"when": {"seat": "crew_role_driver", "location_tags": ["road", "highway"]}}])
	assert_eq(engine.modifier("crew_daniel", "fuel_use"), 0.0, "도로 밖")
	assert_eq(engine.modifier("crew_daniel", "fuel_use", {"location_tags": ["road"]}), -15.0)
	engine.set_context("crew_daniel", {"seat": ""})
	assert_eq(engine.modifier("crew_daniel", "fuel_use", {"location_tags": ["road"]}), 0.0, "하차하면 없음")


func test_subtype_specific_effects() -> void:
	var engine := _engine()
	_add(engine, "crew_gareth", "trait", "innate", [
		{"id": "shotgun", "kind": "modifier", "key": "damage", "subtype": "shotgun", "value": 15},
		{"id": "all", "kind": "modifier", "key": "damage", "value": 5}])
	assert_eq(engine.modifier("crew_gareth", "damage", {"subtype": "shotgun"}), 20.0)
	assert_eq(engine.modifier("crew_gareth", "damage", {"subtype": "pistol"}), 5.0)


func test_squad_aura_only_largest_per_group() -> void:
	var engine := _engine()
	engine.add_owner("crew_chloe", {"seat": "crew_role_commander"})
	engine.add_owner("crew_tom")
	_add(engine, "crew_chloe", "trait", "innate", [{"id": "aura", "kind": "modifier", "key": "morale", "value": 10,
		"scope": "squad", "aura_group": "morale_aura", "when": {"seat": "crew_role_commander"}}])
	_add(engine, "crew_arthur", "eqp_beret", "item", [{"id": "aura", "kind": "modifier", "key": "morale", "value": 5,
		"scope": "squad", "aura_group": "morale_aura"}])
	_add(engine, "crew_eleanor", "trait", "innate", [{"id": "cmd", "kind": "modifier", "key": "action_speed", "value": 20,
		"scope": "nearby", "aura_group": "command_aura"}])
	assert_eq(engine.modifier("crew_tom", "morale"), 10.0, "클로이 +10과 베레모 +5 중 큰 것만")
	engine.set_context("crew_chloe", {"seat": "crew_role_driver"})
	assert_eq(engine.modifier("crew_tom", "morale"), 5.0, "클로이가 전차장이 아니면 베레모")
	assert_eq(engine.modifier("crew_tom", "action_speed"), 0.0, "주변 아우라는 nearby에 있어야")
	assert_eq(engine.modifier("crew_tom", "action_speed", {"nearby": ["crew_eleanor"]}), 20.0)
	assert_eq(engine.modifier("crew_eleanor", "action_speed"), 20.0, "자신에게도 적용")


func test_lacks_source_weakness() -> void:
	# 매기: 돋보기 안경을 잃으면 사격·정비 -10
	var engine := _engine()
	_add(engine, "crew_maggie", "weak_presbyopia", "innate", [
		{"id": "aim", "kind": "modifier", "key": "stat_aim", "value": -10, "when": {"lacks_source": "eqp_reading_glasses"}},
		{"id": "mech", "kind": "modifier", "key": "stat_mechanic", "value": -10, "when": {"lacks_source": "eqp_reading_glasses"}}])
	_add(engine, "crew_maggie", "eqp_reading_glasses", "item", [])
	assert_eq(engine.modifier("crew_maggie", "stat_aim"), 0.0)
	engine.remove_source("crew_maggie", "eqp_reading_glasses")
	assert_eq(engine.modifier("crew_maggie", "stat_mechanic"), -10.0)


func test_trigger_output_on_event_with_self_other_match() -> void:
	var bus := GameEventBus.new()
	var engine := _engine(false, bus)
	_add(engine, "crew_chloe", "weak", "innate", [{"id": "grief", "kind": "trigger", "on": "crew_died",
		"match": {"crew_id": "$other"}, "output": {"key": "morale", "value": -10}}])
	var fired: Array = []
	engine.effect_fired.connect(func(o: String, s: String, e: String, out: Dictionary, p: Dictionary) -> void:
		fired.append([o, s, e, out["value"], p["crew_id"]]))
	bus.emit_event(&"crew_died", {"crew_id": "crew_chloe"})
	assert_eq(fired, [], "자기 자신의 사망에는 반응 안 함")
	bus.emit_event(&"crew_died", {"crew_id": "crew_tom"})
	assert_eq(fired, [["crew_chloe", "weak", "grief", -10, "crew_tom"]])


func test_trigger_grant_until_event() -> void:
	# 소피: 휴식 없이 하루가 지나면 사격 -10, 휴식하면 회복
	var bus := GameEventBus.new()
	var engine := _engine(false, bus)
	_add(engine, "crew_sophie", "weak", "innate", [{"id": "tired", "kind": "trigger", "on": "day_passed",
		"match": {"rested": false}, "grant": {"key": "stat_aim", "value": -10, "until": "rested"}}])
	bus.emit_event(&"day_passed", {"day": 2, "rested": true})
	assert_eq(engine.modifier("crew_sophie", "stat_aim"), 0.0)
	bus.emit_event(&"day_passed", {"day": 3, "rested": false})
	bus.emit_event(&"day_passed", {"day": 4, "rested": false})
	var b: Dictionary = engine.breakdown("crew_sophie", "stat_aim")
	assert_eq(b["timed"], -10.0, "다시 발동해도 쌓이지 않음")
	bus.emit_event(&"rested", {"crew_ids": ["crew_sophie"]})
	assert_eq(engine.modifier("crew_sophie", "stat_aim"), 0.0)


func test_timed_grant_expires_with_advance() -> void:
	var engine := _engine()
	_add(engine, "crew_a", "eqp_adrenaline", "item", [{"id": "use", "kind": "active",
		"grant": {"key": "move", "value": 15, "duration_s": 10}}])
	assert_true(engine.activate("crew_a", "eqp_adrenaline", "use"))
	engine.advance(4.0)
	engine.advance(4.0)
	assert_eq(engine.modifier("crew_a", "move"), 15.0)
	engine.advance(2.5)
	assert_eq(engine.modifier("crew_a", "move"), 0.0)


func test_daily_active_and_run_unlock_uses() -> void:
	var bus := GameEventBus.new()
	var engine := _engine(false, bus)
	_add(engine, "crew_david", "itm_bible", "item", [{"id": "pray", "kind": "active", "uses": {"count": 1, "per": "day"},
		"output": {"key": "morale", "value": 10}}])
	_add(engine, "crew_leah", "trait", "innate", [{"id": "revive", "kind": "unlock", "action": "auto_revive",
		"uses": {"count": 1, "per": "run"}}])
	assert_true(engine.activate("crew_david", "itm_bible", "pray"))
	assert_true(not engine.activate("crew_david", "itm_bible", "pray"), "하루 1회")
	assert_true(engine.has_unlock("crew_leah", "auto_revive"))
	assert_true(engine.consume_unlock("crew_leah", "auto_revive"))
	assert_true(not engine.has_unlock("crew_leah", "auto_revive"), "런 1회")
	bus.emit_event(&"day_passed", {"day": 2, "rested": true})
	assert_eq(engine.uses_left("crew_david", "itm_bible", "pray"), 1)
	assert_true(not engine.has_unlock("crew_leah", "auto_revive"), "하루가 지나도 런 횟수는 유지")
	bus.emit_event(&"run_started", {"seed": 7})
	assert_true(engine.has_unlock("crew_leah", "auto_revive"), "새 런에서 초기화")


func test_reveals_and_unlock_list() -> void:
	var engine := _engine()
	_add(engine, "crew_daniel", "trait", "innate", [{"id": "a", "kind": "reveal", "reveal": "poi_garage"},
		{"id": "b", "kind": "reveal", "reveal": "poi_fuel_station"}])
	_add(engine, "crew_owen", "trait", "innate", [{"id": "a", "kind": "reveal", "reveal": "poi_fuel_station"}])
	_add(engine, "crew_ian", "trait", "innate", [{"id": "a", "kind": "unlock", "action": "silent_open"}])
	assert_eq(engine.reveals(), ["poi_fuel_station", "poi_garage"] as Array[String])
	assert_eq(engine.unlocks("crew_ian"), ["silent_open"] as Array[String])
	assert_true(not engine.has_unlock("crew_owen", "silent_open"))


func test_validation_rejects_bad_effects() -> void:
	var engine := _engine(false, GameEventBus.new())
	var bad: Array = [
		[{"id": "x", "kind": "modifier", "key": "fuel_usage", "value": -15}],
		[{"id": "x", "kind": "modifier", "key": "fuel_use", "value": "15"}],
		[{"id": "x", "kind": "modifier", "key": "morale", "value": 5, "scope": "squad"}],
		[{"id": "x", "kind": "trigger", "on": "crew_dide", "output": {"key": "morale", "value": -1}}],
		[{"id": "x", "kind": "trigger", "on": "crew_died"}],
		[{"id": "x", "kind": "active", "grant": {"key": "move", "value": 5}}],
		[{"id": "x", "kind": "unlock", "action": "a", "uses": {"count": 0, "per": "run"}}],
		[{"id": "x", "kind": "reveal", "reveal": "poi", "when": {"weather": "rain"}}],
		[{"id": "x", "kind": "modifier", "key": "move", "value": 1, "valu": 2}],
		[{"id": "x", "kind": "reveal", "reveal": "a"}, {"id": "x", "kind": "reveal", "reveal": "b"}],
	]
	for effects: Array in bad:
		var errors: Array[String] = engine.add_source("crew_a", "src", "innate", effects)
		assert_true(not errors.is_empty(), "거부해야 함: " + JSON.stringify(effects))
	assert_true(not engine.add_source("crew_a", "src", "loot", []).is_empty(), "origin 검사")
	assert_true(not engine.has_source("crew_a", "src"), "실패하면 붙지 않음")
