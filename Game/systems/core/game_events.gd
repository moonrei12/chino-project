## CORE-008: 게임 이벤트 버스 오토로드 (이름: Events).
## GameEventBus를 감싸고, GameState의 런 시작/종료를 이벤트로 다시 알린다.
##   Events.emit_event(&"crew_died", {"crew_id": "crew_maggie_hollis"})
##   Events.subscribe(&"day_passed", _on_day_passed)   # func _on_day_passed(type, payload)
extends Node

signal event_emitted(type: StringName, payload: Dictionary)

var bus := GameEventBus.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus.event_emitted.connect(_on_bus_event)
	GameState.run_started.connect(_on_run_started)
	GameState.run_ended.connect(_on_run_ended)


func emit_event(type: StringName, payload: Dictionary = {}) -> bool:
	return bus.emit_event(type, payload)


func subscribe(type: StringName, callback: Callable) -> bool:
	return bus.subscribe(type, callback)


func unsubscribe(type: StringName, callback: Callable) -> void:
	bus.unsubscribe(type, callback)


func register_type(type: StringName, required_keys: Array = []) -> bool:
	return bus.register_type(type, required_keys)


func _on_bus_event(type: StringName, payload: Dictionary) -> void:
	event_emitted.emit(type, payload)


func _on_run_started(run_seed: int) -> void:
	bus.emit_event(&"run_started", {"seed": run_seed})


func _on_run_ended(result: StringName) -> void:
	bus.emit_event(&"run_ended", {"result": result})
