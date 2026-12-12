extends TestCase


func _recorder(log: Array) -> Callable:
	return func(type: StringName, payload: Dictionary) -> void: log.append([type, payload])


func test_delivers_to_type_and_any_subscribers() -> void:
	var bus := GameEventBus.new()
	var typed: Array = []
	var all: Array = []
	bus.subscribe(&"crew_died", _recorder(typed))
	bus.subscribe(GameEventBus.ANY, _recorder(all))
	assert_true(bus.emit_event(&"crew_died", {"crew_id": "crew_a"}))
	assert_true(bus.emit_event(&"npc_died", {"npc_id": "npc_b"}))
	assert_eq(typed, [[&"crew_died", {"crew_id": "crew_a"}]])
	assert_eq(all.size(), 2)
	assert_eq(all[1][0], &"npc_died")


func test_rejects_unknown_type_and_missing_keys() -> void:
	var bus := GameEventBus.new()
	var all: Array = []
	bus.subscribe(GameEventBus.ANY, _recorder(all))
	assert_true(not bus.emit_event(&"crew_dide", {"crew_id": "crew_a"}), "오타 거부")
	assert_true(not bus.emit_event(&"day_passed", {"day": 2}), "rested 누락 거부")
	assert_true(bus.last_error.contains("rested"))
	assert_true(not bus.subscribe(&"no_such_event", _recorder(all)))
	assert_eq(all, [])


func test_register_type() -> void:
	var bus := GameEventBus.new()
	assert_true(bus.register_type(&"fuel_empty", ["tank_id"]))
	assert_true(bus.register_type(&"fuel_empty", ["tank_id"]), "같은 키로 재등록은 허용")
	assert_true(not bus.register_type(&"fuel_empty", ["other"]), "다른 키로 재등록 거부")
	assert_true(not bus.register_type(GameEventBus.ANY))
	assert_true(bus.has_type(&"fuel_empty"))
	assert_true(bus.emit_event(&"fuel_empty", {"tank_id": "tank_tiger_test"}))


func test_events_emitted_during_dispatch_are_queued_in_order() -> void:
	var bus := GameEventBus.new()
	var order: Array = []
	bus.subscribe(&"crew_died", func(_t: StringName, p: Dictionary) -> void:
		order.append("died:" + p["crew_id"])
		bus.emit_event(&"npc_died", {"npc_id": "npc_follow"}))
	bus.subscribe(&"crew_died", func(_t: StringName, _p: Dictionary) -> void: order.append("second"))
	bus.subscribe(&"npc_died", func(_t: StringName, p: Dictionary) -> void: order.append("npc:" + p["npc_id"]))
	bus.emit_event(&"crew_died", {"crew_id": "crew_a"})
	assert_eq(order, ["died:crew_a", "second", "npc:npc_follow"], "현재 이벤트의 모든 구독자 뒤에 다음 이벤트")


func test_payload_is_read_only_copy() -> void:
	var bus := GameEventBus.new()
	var payload: Dictionary = {"crew_id": "crew_a"}
	var seen: Array = []
	bus.subscribe(&"crew_died", func(_t: StringName, p: Dictionary) -> void:
		seen.append(p.is_read_only()))
	bus.subscribe(&"crew_died", func(_t: StringName, p: Dictionary) -> void: seen.append(p["crew_id"]))
	bus.emit_event(&"crew_died", payload)
	payload["crew_id"] = "changed_after"
	assert_eq(seen, [true, "crew_a"])


func test_unsubscribe_and_duplicate_subscribe() -> void:
	var bus := GameEventBus.new()
	var log: Array = []
	var cb := _recorder(log)
	bus.subscribe(&"rested", cb)
	bus.subscribe(&"rested", cb)
	bus.emit_event(&"rested", {"crew_ids": []})
	assert_eq(log.size(), 1, "같은 콜백 중복 등록 안 됨")
	bus.unsubscribe(&"rested", cb)
	bus.emit_event(&"rested", {"crew_ids": []})
	assert_eq(log.size(), 1)


func test_event_emitted_signal() -> void:
	var bus := GameEventBus.new()
	var log: Array = []
	bus.event_emitted.connect(_recorder(log))
	bus.emit_event(&"horde_spotted", {"size": 30})
	assert_eq(log, [[&"horde_spotted", {"size": 30}]])
