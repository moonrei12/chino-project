## CREW-005: 효과 엔진 (엔진 노드와 무관한 순수 로직).
## 캐릭터 특성·약점, 장비·아이템 효과를 하나의 데이터 형식으로 처리한다.
## 오토로드 Effects가 이 클래스를 감싸서 DataDB 설정과 이벤트 버스(CORE-008)를 연결한다.
##
## 효과 하나는 Dictionary다 (형식은 System/17_Data_Table/DATA_Schema.md "효과 형식"):
##   {"id": "fuel_road", "kind": "modifier", "key": "fuel_use", "value": -15,
##    "when": {"seat": "crew_role_driver", "location_tags": ["road"]}}
## kind
##   modifier 수치 보정. scope가 squad/nearby면 분대 아우라(같은 aura_group 중 절댓값 최대 1개만)
##   unlock   행동 해금 (has_unlock / consume_unlock)
##   reveal   정보 공개 (reveals)
##   trigger  이벤트가 오면 output(외부 시스템에 알림) 또는 grant(시간 제한 보정)를 낸다
##   active   사용형 (activate). 하루 1회 소모품 등
## 출처(origin)는 "innate"(능력치·특성·약점·기본 소지품)와 "item"(잃을 수 있는 장비·아이템)으로 나누어
## breakdown()에서 따로 보여 준다. 상한은 effects.json의 caps_enabled가 true일 때만 적용한다.
class_name EffectEngine
extends RefCounted

## 트리거·사용형 효과의 output. 사기 변화 같은 외부 시스템 반영은 구독자가 한다.
signal effect_fired(owner_id: String, source_id: String, effect_id: String, output: Dictionary, event_payload: Dictionary)
## 보정 결과가 바뀌었을 수 있을 때 (출처 추가·제거, 시간 보정 시작·만료, 상황 변경).
signal modifiers_changed(owner_id: String)

const KEY_PREFIX: String = "fxkey_"
const KINDS: Array[String] = ["modifier", "unlock", "reveal", "trigger", "active"]
const ORIGINS: Array[String] = ["innate", "item"]
const SCOPES: Array[String] = ["self", "squad", "nearby"]
const USE_PERIODS: Array[String] = ["run", "day"]
const WHEN_KEYS: Array[String] = ["seat", "location_tags", "states", "not_states", "has_source", "lacks_source"]
const FIELDS: Dictionary = {
	"modifier": ["key", "value", "subtype", "scope", "aura_group", "when"],
	"unlock": ["action", "uses", "when"],
	"reveal": ["reveal", "when"],
	"trigger": ["on", "match", "output", "grant", "uses", "when"],
	"active": ["output", "grant", "uses", "when"],
}
## match 값에서 이벤트 대상이 이 효과의 주인인지 / 아닌지.
const MATCH_SELF: String = "$self"
const MATCH_OTHER: String = "$other"

var last_errors: Array[String] = []

var _keys: Dictionary = {}
var _caps_enabled: bool = false
var _item_stat_bonus_cap: float = 0.0
var _bus: GameEventBus = null
## owner_id -> {"context": Dictionary, "sources": {source_id: {"origin": String, "effects": Array}}}
var _owners: Dictionary = {}
## 시간·이벤트로 끝나는 보정. {owner, source_id, effect_id, key, value, subtype, timed, remaining_s, until}
var _grants: Array[Dictionary] = []
var _uses_run: Dictionary = {}
var _uses_day: Dictionary = {}


## settings: effect_settings 레코드, key_records: effect_keys 레코드 목록 (DataDB 형식).
func configure(settings: Dictionary, key_records: Array) -> void:
	_caps_enabled = bool(settings.get("caps_enabled", false))
	_item_stat_bonus_cap = float(settings.get("item_stat_bonus_cap", 0.0))
	_keys.clear()
	for record: Dictionary in key_records:
		var key: String = String(record["id"]).trim_prefix(KEY_PREFIX)
		_keys[key] = record.duplicate(true)


func caps_enabled() -> bool:
	return _caps_enabled


func has_key(key: String) -> bool:
	return _keys.has(key)


func key_unit(key: String) -> String:
	return _keys.get(key, {}).get("unit", "")


## 이벤트 버스를 연결하면 trigger 효과가 동작하고, 효과의 "on" 이벤트 종류도 검증한다.
func connect_bus(bus: GameEventBus) -> void:
	if _bus != null:
		_bus.unsubscribe(GameEventBus.ANY, handle_event)
	_bus = bus
	if bus != null:
		bus.subscribe(GameEventBus.ANY, handle_event)


# ---------------------------------------------------------------- 주인과 출처

## 주인(승무원 등)을 등록한다. squad 범위 아우라는 등록된 모든 주인에게 간다.
func add_owner(owner_id: String, context: Dictionary = {}) -> void:
	if not _owners.has(owner_id):
		_owners[owner_id] = {"context": {}, "sources": {}}
	set_context(owner_id, context)


func remove_owner(owner_id: String) -> void:
	_owners.erase(owner_id)
	_grants = _grants.filter(func(g: Dictionary) -> bool: return g["owner"] != owner_id)
	_emit_changed_all()


func has_owner(owner_id: String) -> bool:
	return _owners.has(owner_id)


## 주인의 상황: seat(좌석 역할 ID, 하차면 ""), location_tags, states. 넘긴 키만 바꾼다.
func set_context(owner_id: String, context: Dictionary) -> void:
	if not _owners.has(owner_id):
		add_owner(owner_id)
	var current: Dictionary = _owners[owner_id]["context"]
	current.merge(context.duplicate(true), true)
	_emit_changed_all()


func get_context(owner_id: String) -> Dictionary:
	return _owners.get(owner_id, {}).get("context", {}).duplicate(true)


## 출처(특성, 약점, 장비 하나 등)의 효과 목록을 붙인다. 검증 오류가 있으면 하나도 붙이지 않고 오류 목록을 돌려준다.
## 같은 source_id면 교체한다. 사용 횟수 기록은 출처를 뗐다 붙여도 유지된다.
func add_source(owner_id: String, source_id: String, origin: String, effects: Array) -> Array[String]:
	var errors: Array[String] = validate_effects(effects, source_id)
	if not origin in ORIGINS:
		errors.append("%s: origin must be one of %s" % [source_id, ORIGINS])
	if source_id.is_empty():
		errors.append("source_id must not be empty")
	last_errors = errors
	if not errors.is_empty():
		push_warning("EffectEngine: " + "; ".join(errors))
		return errors
	if not _owners.has(owner_id):
		add_owner(owner_id)
	_owners[owner_id]["sources"][source_id] = {"origin": origin, "effects": effects.duplicate(true)}
	_emit_changed_all()
	return errors


## 아이템을 잃거나 벗으면 호출한다. 그 출처가 준 시간 보정도 함께 사라진다.
func remove_source(owner_id: String, source_id: String) -> void:
	if not _owners.has(owner_id):
		return
	_owners[owner_id]["sources"].erase(source_id)
	_grants = _grants.filter(func(g: Dictionary) -> bool:
		return not (g["owner"] == owner_id and g["source_id"] == source_id))
	_emit_changed_all()


func has_source(owner_id: String, source_id: String) -> bool:
	return _owners.has(owner_id) and _owners[owner_id]["sources"].has(source_id)


# ---------------------------------------------------------------- 수치 보정

## 키 하나의 보정을 출처별로 나눠 돌려준다. ctx는 이번 조회의 상황
## (subtype: 무기 종류·장소 태그 등 세부 대상, location_tags, states, seat, nearby: 주변 주인 ID 목록).
## {key, unit, innate, item, aura, timed, raw, total, capped}
func breakdown(owner_id: String, key: String, ctx: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"key": key, "unit": key_unit(key), "innate": 0.0, "item": 0.0, "aura": 0.0,
		"timed": 0.0, "raw": 0.0, "total": 0.0, "capped": false}
	if not _keys.has(key):
		push_warning("EffectEngine: unknown modifier key " + key)
		return result
	if not _owners.has(owner_id):
		return result
	var subtype: String = String(ctx.get("subtype", ""))
	var own_ctx: Dictionary = _merged_context(owner_id, ctx)
	for source_id: String in _sorted(_owners[owner_id]["sources"]):
		var source: Dictionary = _owners[owner_id]["sources"][source_id]
		for effect: Dictionary in source["effects"]:
			if _is_modifier(effect, key, subtype) and _scope(effect) == "self" \
					and _conditions_met(owner_id, effect, own_ctx):
				result[source["origin"]] += float(effect["value"])
	result["aura"] = _aura_total(owner_id, key, subtype, ctx)
	for grant: Dictionary in _grants:
		if grant["owner"] == owner_id and grant["key"] == key and _subtype_matches(grant["subtype"], subtype):
			result["timed"] += float(grant["value"])
	var item: float = result["item"]
	if _caps_enabled and key.begins_with("stat_"):
		item = minf(item, _item_stat_bonus_cap)
	var raw: float = result["innate"] + result["item"] + result["aura"] + result["timed"]
	var total: float = result["innate"] + item + result["aura"] + result["timed"]
	if _caps_enabled:
		var spec: Dictionary = _keys[key]
		if spec.has("cap_min"):
			total = maxf(total, float(spec["cap_min"]))
		if spec.has("cap_max"):
			total = minf(total, float(spec["cap_max"]))
	result["raw"] = raw
	result["total"] = total
	result["capped"] = not is_equal_approx(raw, total)
	return result


## 합친 보정 값 (pct면 퍼센트 숫자, pts면 점수).
func modifier(owner_id: String, key: String, ctx: Dictionary = {}) -> float:
	return breakdown(owner_id, key, ctx)["total"]


## 기본값에 보정을 적용한다. pct: base * (1 + total/100), pts: base + total.
func apply(owner_id: String, key: String, base: float, ctx: Dictionary = {}) -> float:
	var total: float = modifier(owner_id, key, ctx)
	if key_unit(key) == "pct":
		return base * (1.0 + total / 100.0)
	return base + total


# ---------------------------------------------------------------- 해금·공개·사용

func has_unlock(owner_id: String, action: String, ctx: Dictionary = {}) -> bool:
	return not _find_unlock(owner_id, action, ctx).is_empty()


## 해금 행동을 실제로 썼을 때 호출한다. 횟수 제한이 있으면 1 소모한다.
func consume_unlock(owner_id: String, action: String, ctx: Dictionary = {}) -> bool:
	var found: Dictionary = _find_unlock(owner_id, action, ctx)
	if found.is_empty():
		return false
	_use(owner_id, found["source_id"], found["effect"])
	return true


func unlocks(owner_id: String, ctx: Dictionary = {}) -> Array[String]:
	var result: Array[String] = []
	if not _owners.has(owner_id):
		return result
	var own_ctx: Dictionary = _merged_context(owner_id, ctx)
	for source_id: String in _sorted(_owners[owner_id]["sources"]):
		for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
			if effect["kind"] == "unlock" and not effect["action"] in result \
					and _conditions_met(owner_id, effect, own_ctx) and _has_uses(owner_id, source_id, effect):
				result.append(effect["action"])
	result.sort()
	return result


## 모든 주인의 정보 공개 태그 (지도 POI 등). 중복 없이 정렬.
func reveals() -> Array[String]:
	var result: Array[String] = []
	for owner_id: String in _sorted(_owners):
		var own_ctx: Dictionary = _merged_context(owner_id, {})
		for source_id: String in _sorted(_owners[owner_id]["sources"]):
			for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
				if effect["kind"] == "reveal" and not effect["reveal"] in result \
						and _conditions_met(owner_id, effect, own_ctx):
					result.append(effect["reveal"])
	result.sort()
	return result


## 사용형 효과(하루 1회 소모품 등)를 쓴다. 조건·횟수가 맞으면 output/grant를 내고 true.
func activate(owner_id: String, source_id: String, effect_id: String) -> bool:
	if not has_source(owner_id, source_id):
		return false
	for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
		if effect["kind"] == "active" and effect["id"] == effect_id:
			if not _conditions_met(owner_id, effect, _merged_context(owner_id, {})):
				return false
			if not _has_uses(owner_id, source_id, effect):
				return false
			_fire(owner_id, source_id, effect, {})
			return true
	return false


func uses_left(owner_id: String, source_id: String, effect_id: String) -> int:
	if not has_source(owner_id, source_id):
		return 0
	for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
		if effect["id"] == effect_id:
			if not effect.has("uses"):
				return -1
			return int(effect["uses"]["count"]) - _used_count(owner_id, source_id, effect)
	return 0


# ---------------------------------------------------------------- 이벤트와 시간

## 이벤트 버스 구독 콜백. 순서: 기간 초기화 → until 보정 만료 → 트리거 발동.
func handle_event(type: StringName, payload: Dictionary) -> void:
	if type == &"run_started":
		reset_run()
	elif type == &"day_passed":
		_uses_day.clear()
	var expired: Array[Dictionary] = _grants.filter(func(g: Dictionary) -> bool: return g["until"] == String(type))
	if not expired.is_empty():
		_grants = _grants.filter(func(g: Dictionary) -> bool: return g["until"] != String(type))
		for grant: Dictionary in expired:
			modifiers_changed.emit(grant["owner"])
	for owner_id: String in _sorted(_owners):
		if not _owners.has(owner_id):
			continue
		var own_ctx: Dictionary = _merged_context(owner_id, {})
		for source_id: String in _sorted(_owners[owner_id]["sources"]):
			for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
				if effect["kind"] != "trigger" or effect["on"] != String(type):
					continue
				if _event_matches(owner_id, effect.get("match", {}), payload) \
						and _conditions_met(owner_id, effect, own_ctx) and _has_uses(owner_id, source_id, effect):
					_fire(owner_id, source_id, effect, payload)


## 게임 시간 진행. duration_s 보정을 줄이고 끝난 것을 지운다.
func advance(delta: float) -> void:
	var changed: Array[String] = []
	for grant: Dictionary in _grants:
		if grant["timed"]:
			grant["remaining_s"] -= delta
			if grant["remaining_s"] <= 0.0 and not grant["owner"] in changed:
				changed.append(grant["owner"])
	if changed.is_empty():
		return
	_grants = _grants.filter(func(g: Dictionary) -> bool: return not g["timed"] or g["remaining_s"] > 0.0)
	for owner_id: String in changed:
		modifiers_changed.emit(owner_id)


## 새 런: 사용 횟수와 시간 보정을 모두 지운다. 주인·출처는 유지한다.
func reset_run() -> void:
	_uses_run.clear()
	_uses_day.clear()
	_grants.clear()
	_emit_changed_all()


func active_grants(owner_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for grant: Dictionary in _grants:
		if grant["owner"] == owner_id:
			result.append(grant.duplicate())
	return result


# ---------------------------------------------------------------- 검증

func validate_effects(effects: Array, source_id: String = "") -> Array[String]:
	var errors: Array[String] = []
	var seen: Array[String] = []
	for i: int in effects.size():
		var path: String = "%s[%d]" % [source_id, i]
		var effect: Variant = effects[i]
		if not effect is Dictionary:
			errors.append(path + ": expected object")
			continue
		if not effect.get("id") is String or String(effect["id"]).is_empty():
			errors.append(path + ".id: expected string")
		elif effect["id"] in seen:
			errors.append(path + ".id: duplicate " + effect["id"])
		else:
			seen.append(effect["id"])
			path += "(" + effect["id"] + ")"
		var kind: Variant = effect.get("kind")
		if not kind in KINDS:
			errors.append("%s.kind: expected one of %s" % [path, KINDS])
			continue
		for field: String in effect:
			if field != "id" and field != "kind" and not field.begins_with("_") and not field in FIELDS[kind]:
				errors.append(path + "." + field + ": unknown field for " + kind)
		match kind:
			"modifier":
				_validate_change(effect, path, false, errors)
				var scope: Variant = effect.get("scope", "self")
				if not scope in SCOPES:
					errors.append("%s.scope: expected one of %s" % [path, SCOPES])
				elif scope != "self" and not _is_text(effect.get("aura_group")):
					errors.append(path + ".aura_group: required for squad/nearby scope")
			"unlock":
				if not _is_text(effect.get("action")):
					errors.append(path + ".action: expected string")
			"reveal":
				if not _is_text(effect.get("reveal")):
					errors.append(path + ".reveal: expected string")
			"trigger":
				if not _is_text(effect.get("on")):
					errors.append(path + ".on: expected event type")
				elif _bus != null and not _bus.has_type(StringName(effect["on"])):
					errors.append(path + ".on: unknown event type " + effect["on"])
				if effect.has("match") and not effect["match"] is Dictionary:
					errors.append(path + ".match: expected object")
		if kind == "trigger" or kind == "active":
			if not effect.has("output") and not effect.has("grant"):
				errors.append(path + ": needs output or grant")
			if effect.has("output"):
				_validate_change(effect["output"], path + ".output", false, errors)
			if effect.has("grant"):
				_validate_change(effect["grant"], path + ".grant", true, errors)
		if effect.has("uses"):
			var uses: Variant = effect["uses"]
			if not uses is Dictionary or not _is_positive_int(uses.get("count")) or not uses.get("per") in USE_PERIODS:
				errors.append("%s.uses: expected {count: 양의 정수, per: %s}" % [path, USE_PERIODS])
		if effect.has("when"):
			_validate_when(effect["when"], path + ".when", errors)
	return errors


func _validate_change(change: Variant, path: String, is_grant: bool, errors: Array[String]) -> void:
	if not change is Dictionary:
		errors.append(path + ": expected object")
		return
	if not change.get("key") is String or not _keys.has(change["key"]):
		errors.append(path + ".key: unknown modifier key " + str(change.get("key")))
	var value: Variant = change.get("value")
	if not (value is int or value is float) or not is_finite(float(value)):
		errors.append(path + ".value: expected number")
	if change.has("subtype") and not _is_text(change["subtype"]):
		errors.append(path + ".subtype: expected string")
	if not is_grant:
		return
	for field: String in change:
		if not field in ["key", "value", "subtype", "duration_s", "until"]:
			errors.append(path + "." + field + ": unknown field")
	var has_duration: bool = change.has("duration_s")
	var has_until: bool = change.has("until")
	if has_duration == has_until:
		errors.append(path + ": needs exactly one of duration_s or until")
	elif has_duration and not ((change["duration_s"] is int or change["duration_s"] is float) and change["duration_s"] > 0):
		errors.append(path + ".duration_s: expected positive number")
	elif has_until and not _is_text(change["until"]):
		errors.append(path + ".until: expected event type")
	elif has_until and _bus != null and not _bus.has_type(StringName(change["until"])):
		errors.append(path + ".until: unknown event type " + change["until"])


func _validate_when(when: Variant, path: String, errors: Array[String]) -> void:
	if not when is Dictionary:
		errors.append(path + ": expected object")
		return
	for field: String in when:
		if not field in WHEN_KEYS:
			errors.append(path + "." + field + ": unknown condition")
			continue
		var value: Variant = when[field]
		var ok: bool = _is_text(value) or (value is Array and value.all(func(v: Variant) -> bool: return _is_text(v)))
		if field in ["has_source", "lacks_source"]:
			ok = _is_text(value)
		if not ok:
			errors.append(path + "." + field + ": expected string or array of strings")


# ---------------------------------------------------------------- 내부

func _is_modifier(effect: Dictionary, key: String, subtype: String) -> bool:
	return effect["kind"] == "modifier" and effect["key"] == key \
		and _subtype_matches(String(effect.get("subtype", "")), subtype)


## 효과에 subtype이 없으면 모든 세부 대상에 적용, 있으면 조회 subtype과 같을 때만.
func _subtype_matches(effect_subtype: String, query_subtype: String) -> bool:
	return effect_subtype.is_empty() or effect_subtype == query_subtype


func _scope(effect: Dictionary) -> String:
	return String(effect.get("scope", "self"))


## 같은 aura_group에서는 절댓값이 가장 큰 1개만. 조건은 아우라를 내는 주인의 상황으로 판단한다.
func _aura_total(target_id: String, key: String, subtype: String, ctx: Dictionary) -> float:
	var nearby: Array = ctx.get("nearby", [])
	var best: Dictionary = {}
	for owner_id: String in _sorted(_owners):
		var scope_ok_squad: bool = true
		var scope_ok_nearby: bool = owner_id == target_id or owner_id in nearby
		var own_ctx: Dictionary = _merged_context(owner_id, {})
		for source_id: String in _sorted(_owners[owner_id]["sources"]):
			for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
				var scope: String = _scope(effect)
				if scope == "self" or not _is_modifier(effect, key, subtype):
					continue
				if (scope == "squad" and not scope_ok_squad) or (scope == "nearby" and not scope_ok_nearby):
					continue
				if not _conditions_met(owner_id, effect, own_ctx):
					continue
				var group: String = effect["aura_group"]
				var value: float = float(effect["value"])
				if not best.has(group) or absf(value) > absf(best[group]):
					best[group] = value
	var total: float = 0.0
	for group: String in best:
		total += best[group]
	return total


func _merged_context(owner_id: String, ctx: Dictionary) -> Dictionary:
	var merged: Dictionary = _owners.get(owner_id, {}).get("context", {}).duplicate(true)
	for key: String in ctx:
		if key != "nearby" and key != "subtype":
			merged[key] = ctx[key]
	return merged


func _conditions_met(owner_id: String, effect: Dictionary, ctx: Dictionary) -> bool:
	var when: Dictionary = effect.get("when", {})
	if when.has("seat") and not String(ctx.get("seat", "")) in _as_list(when["seat"]):
		return false
	if when.has("location_tags"):
		var tags: Array = ctx.get("location_tags", [])
		if not _as_list(when["location_tags"]).any(func(t: String) -> bool: return t in tags):
			return false
	var states: Array = ctx.get("states", [])
	if when.has("states") and not _as_list(when["states"]).all(func(s: String) -> bool: return s in states):
		return false
	if when.has("not_states") and _as_list(when["not_states"]).any(func(s: String) -> bool: return s in states):
		return false
	if when.has("has_source") and not has_source(owner_id, when["has_source"]):
		return false
	if when.has("lacks_source") and has_source(owner_id, when["lacks_source"]):
		return false
	return true


func _event_matches(owner_id: String, match_spec: Dictionary, payload: Dictionary) -> bool:
	for field: String in match_spec:
		if not payload.has(field):
			return false
		var expected: Variant = match_spec[field]
		var actual: Variant = payload[field]
		if expected is String and expected == MATCH_SELF:
			if actual != owner_id:
				return false
		elif expected is String and expected == MATCH_OTHER:
			if actual == owner_id:
				return false
		elif expected is Array:
			if not actual in expected:
				return false
		elif expected != actual:
			return false
	return true


func _find_unlock(owner_id: String, action: String, ctx: Dictionary) -> Dictionary:
	if not _owners.has(owner_id):
		return {}
	var own_ctx: Dictionary = _merged_context(owner_id, ctx)
	for source_id: String in _sorted(_owners[owner_id]["sources"]):
		for effect: Dictionary in _owners[owner_id]["sources"][source_id]["effects"]:
			if effect["kind"] == "unlock" and effect["action"] == action \
					and _conditions_met(owner_id, effect, own_ctx) and _has_uses(owner_id, source_id, effect):
				return {"source_id": source_id, "effect": effect}
	return {}


func _fire(owner_id: String, source_id: String, effect: Dictionary, payload: Dictionary) -> void:
	_use(owner_id, source_id, effect)
	if effect.has("grant"):
		var spec: Dictionary = effect["grant"]
		# 같은 효과가 다시 발동하면 쌓지 않고 새로 고친다.
		_grants = _grants.filter(func(g: Dictionary) -> bool:
			return not (g["owner"] == owner_id and g["source_id"] == source_id and g["effect_id"] == effect["id"]))
		_grants.append({
			"owner": owner_id, "source_id": source_id, "effect_id": effect["id"],
			"key": spec["key"], "value": float(spec["value"]), "subtype": String(spec.get("subtype", "")),
			"timed": spec.has("duration_s"), "remaining_s": float(spec.get("duration_s", 0.0)),
			"until": String(spec.get("until", "")),
		})
		modifiers_changed.emit(owner_id)
	if effect.has("output"):
		effect_fired.emit(owner_id, source_id, effect["id"], effect["output"].duplicate(true), payload)


func _use_key(owner_id: String, source_id: String, effect: Dictionary) -> String:
	return "%s|%s|%s" % [owner_id, source_id, effect["id"]]


func _used_count(owner_id: String, source_id: String, effect: Dictionary) -> int:
	var table: Dictionary = _uses_day if effect["uses"]["per"] == "day" else _uses_run
	return int(table.get(_use_key(owner_id, source_id, effect), 0))


func _has_uses(owner_id: String, source_id: String, effect: Dictionary) -> bool:
	if not effect.has("uses"):
		return true
	return _used_count(owner_id, source_id, effect) < int(effect["uses"]["count"])


func _use(owner_id: String, source_id: String, effect: Dictionary) -> void:
	if not effect.has("uses"):
		return
	var table: Dictionary = _uses_day if effect["uses"]["per"] == "day" else _uses_run
	var key: String = _use_key(owner_id, source_id, effect)
	table[key] = int(table.get(key, 0)) + 1


func _emit_changed_all() -> void:
	for owner_id: String in _sorted(_owners):
		modifiers_changed.emit(owner_id)


static func _sorted(dict: Dictionary) -> Array:
	var keys: Array = dict.keys()
	keys.sort()
	return keys


static func _as_list(value: Variant) -> Array:
	return value if value is Array else [value]


static func _is_text(value: Variant) -> bool:
	return value is String and not value.is_empty()


static func _is_positive_int(value: Variant) -> bool:
	return (value is int or value is float) and value > 0 and value == floor(value)
