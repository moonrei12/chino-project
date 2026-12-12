## VFX-001. One registered state per live target, regardless of mesh count.
extends Node

var _targets: Dictionary = {}
var _engine: EffectEngine
var _applied: Dictionary = {}


func _ready() -> void:
	bind(Events, Effects.engine)


func bind(events: Node, engine: EffectEngine) -> void:
	_engine = engine
	events.register_type(&"contaminated", ["target_id", "kind", "amount"])
	events.register_type(&"washed", ["target_id", "amount"])
	events.subscribe(&"contaminated", _on_event)
	events.subscribe(&"washed", _on_event)
	events.subscribe(&"run_started", _on_event)


func register_target(target_id: String, state: ContaminationState) -> bool:
	if target_id.is_empty() or _targets.has(target_id):
		return false
	_targets[target_id] = state
	_applied[target_id] = {}
	state.changed.connect(_sync_effects.bind(target_id))
	_sync_effects(target_id)
	return true


func unregister_target(target_id: String, state: ContaminationState) -> void:
	if _targets.get(target_id) != state:
		return
	state.changed.disconnect(_sync_effects.bind(target_id))
	_targets.erase(target_id)
	for source: String in _applied[target_id]:
		_engine.remove_source(target_id, source)
	_applied.erase(target_id)


func state_for(target_id: String) -> ContaminationState:
	return _targets.get(target_id)


func _on_event(type: StringName, payload: Dictionary) -> void:
	if type == &"run_started":
		for target: ContaminationState in _targets.values():
			target.clear()
		return
	var state: ContaminationState = _targets.get(payload["target_id"])
	var amount: Variant = payload["amount"]
	if state == null or not (amount is float or amount is int):
		return
	if type == &"washed":
		state.wash(amount)
	elif payload["kind"] is String or payload["kind"] is StringName:
		state.add(String(payload["kind"]), amount, payload)


func _sync_effects(target_id: String) -> void:
	var state: ContaminationState = _targets[target_id]
	var applied: Dictionary = _applied[target_id]
	for kind: String in ContaminationState.KINDS:
		var source: String = "contam_" + kind
		var effects: Array = state.active_effects(kind, target_id)
		if effects.is_empty():
			if applied.erase(source):
				_engine.remove_source(target_id, source)
		elif applied.get(source) != effects or not _engine.has_source(target_id, source):
			if _engine.add_source(target_id, source, "innate", effects).is_empty():
				applied[source] = effects
