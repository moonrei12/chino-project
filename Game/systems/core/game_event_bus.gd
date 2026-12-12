## CORE-008: 게임 이벤트 버스 (엔진 노드와 무관한 순수 로직).
## "동료 사망", "하루 경과", "무리 발견" 같은 사건을 게임 전체에 알린다.
## 오토로드 Events가 이 클래스를 감싸고, 효과 엔진(CREW-005)·사기(CREW-004) 등이 구독한다.
##
## 규칙
## - 이벤트 종류는 등록된 것만 보낼 수 있다(오타 방지). 종류마다 필수 payload 키가 있다.
## - 구독자가 처리 중에 보낸 이벤트는 큐에 쌓였다가 현재 이벤트 처리가 끝난 뒤 순서대로 전달된다.
## - payload는 읽기 전용 사본으로 전달된다. 구독자끼리 서로의 데이터를 바꿀 수 없다.
class_name GameEventBus
extends RefCounted

## 모든 이벤트가 처리될 때마다 발행된다 (디버그 로그·UI용).
signal event_emitted(type: StringName, payload: Dictionary)

## subscribe(ANY, ...)는 모든 종류를 받는다.
const ANY: StringName = &"*"

## 기본 이벤트 종류와 필수 payload 키. 다른 시스템은 register_type()으로 추가한다.
## crew_id / npc_id는 데이터 ID(crew_..., npc_...)다.
const DEFAULT_TYPES: Dictionary = {
	&"run_started": ["seed"],
	&"run_ended": ["result"],
	&"day_passed": ["day", "rested"],            # rested: 그날 휴식했는지 (bool)
	&"rested": ["crew_ids"],
	&"crew_downed": ["crew_id"],
	&"crew_revived": ["crew_id"],
	&"crew_died": ["crew_id"],
	&"npc_died": ["npc_id"],
	&"horde_spotted": ["size"],
	&"looted": ["crew_id", "target"],            # 약탈 (생존자·NPC 물건)
	&"survivor_attacked": ["crew_id", "npc_id"],
	&"squad_separated": ["crew_id"],             # 분대 이탈
	&"squad_rejoined": ["crew_id"],
	&"zone_changed": ["from_zone", "to_zone", "toward_goal"],
	&"item_gained": ["crew_id", "item_id"],
	&"item_lost": ["crew_id", "item_id"],
	&"item_used": ["crew_id", "item_id"],
	&"seat_changed": ["crew_id", "seat"],        # seat: crew_role_... 또는 "" (하차)
	&"food_eaten": ["crew_id", "item_id", "food_kind"],
}

var last_error: String = ""

var _types: Dictionary = {}
var _subscribers: Dictionary = {}
var _queue: Array[Array] = []
var _dispatching: bool = false


func _init() -> void:
	for type: StringName in DEFAULT_TYPES:
		_types[type] = PackedStringArray(DEFAULT_TYPES[type])


## 새 이벤트 종류를 등록한다. 이미 있으면 필수 키가 같을 때만 true.
func register_type(type: StringName, required_keys: Array = []) -> bool:
	var keys := PackedStringArray(required_keys)
	if type == ANY or String(type).is_empty():
		return _fail("invalid event type name")
	if _types.has(type):
		if _types[type] == keys:
			return true
		return _fail("event type %s already registered with keys %s" % [type, _types[type]])
	_types[type] = keys
	return true


func has_type(type: StringName) -> bool:
	return _types.has(type)


func required_keys(type: StringName) -> PackedStringArray:
	return _types.get(type, PackedStringArray())


func types() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_types.keys())
	result.sort()
	return result


## callback(type: StringName, payload: Dictionary). 같은 콜백을 두 번 등록하지 않는다.
func subscribe(type: StringName, callback: Callable) -> bool:
	if type != ANY and not _types.has(type):
		return _fail("subscribe to unknown event type " + type)
	var list: Array = _subscribers.get(type, [])
	if list.has(callback):
		return true
	list.append(callback)
	_subscribers[type] = list
	return true


func unsubscribe(type: StringName, callback: Callable) -> void:
	var list: Array = _subscribers.get(type, [])
	list.erase(callback)


## 이벤트를 보낸다. 종류가 없거나 필수 키가 빠지면 false이고 아무에게도 전달하지 않는다.
func emit_event(type: StringName, payload: Dictionary = {}) -> bool:
	if not _types.has(type):
		return _fail("unknown event type " + type)
	for key: String in _types[type]:
		if not payload.has(key):
			return _fail("%s: missing payload key %s" % [type, key])
	var frozen: Dictionary = payload.duplicate(true)
	frozen.make_read_only()
	_queue.append([type, frozen])
	if not _dispatching:
		_flush()
	return true


func _flush() -> void:
	_dispatching = true
	while not _queue.is_empty():
		var entry: Array = _queue.pop_front()
		var type: StringName = entry[0]
		var payload: Dictionary = entry[1]
		_deliver(_subscribers.get(type, []), type, payload)
		_deliver(_subscribers.get(ANY, []), type, payload)
		event_emitted.emit(type, payload)
	_dispatching = false


func _deliver(list: Array, type: StringName, payload: Dictionary) -> void:
	# 처리 중 구독 해지에 안전하도록 사본을 돈다. 해제된 객체의 콜백은 버린다.
	for callback: Callable in list.duplicate():
		if not callback.is_valid():
			list.erase(callback)
			continue
		callback.call(type, payload)


func _fail(message: String) -> bool:
	last_error = message
	push_warning("GameEventBus: " + message)
	return false
