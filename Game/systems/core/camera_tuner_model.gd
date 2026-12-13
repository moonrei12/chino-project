## CORE-010: UI 표시 규칙과 문서 변환/검증. 파일 I/O와 노드는 사용하지 않는다.
class_name CameraTunerModel
extends RefCounted

const RECORD_ID: String = "camera_topdown"
const OPEN_BOUND_MARGIN: float = 0.001
const UNBOUNDED_MULTIPLIER: float = 4.0
const MIN_SLIDER_MAX: float = 1.0
const INPUT_STEP: float = 0.001
const FIELDS: Dictionary = {
	"default_height_m": "높이 (m)",
	"pitch_deg": "피치 (°)",
	"yaw_deg": "요 (°)",
	"fov_deg": "시야각 (°)",
	"min_height_m": "최소 높이 (m)",
	"max_height_m": "최대 높이 (m)",
	"follow_speed": "추적 속도",
	"look_ahead_mouse_max_m": "마우스 앞당김 최대 (m)",
	"look_ahead_mouse_deadzone_m": "마우스 데드존 (m)",
	"look_ahead_velocity_factor": "이동 앞당김 배율",
	"look_ahead_velocity_max_m": "이동 앞당김 최대 (m)",
	"shake_max_offset_m": "흔들림 최대 이동 (m)",
	"shake_max_roll_deg": "흔들림 최대 회전 (°)",
	"shake_decay_per_s": "흔들림 초당 감쇠",
	"fire_shake_strength": "사격 흔들림 강도",
}


static func display_range(field: String, file_value: float) -> Dictionary:
	var type: String = DataSchema.record_shape("cameras")[field]
	var bounds: Dictionary = {"min": 0.0, "max": maxf(file_value * UNBOUNDED_MULTIPLIER, MIN_SLIDER_MAX), "allow_greater": false, "allow_lesser": false, "step": INPUT_STEP}
	match type:
		"camera_pitch":
			bounds["min"] = OPEN_BOUND_MARGIN
			bounds["max"] = 90.0 - OPEN_BOUND_MARGIN
		"camera_fov":
			bounds["min"] = 1.0
			bounds["max"] = 179.0
		"ratio":
			bounds["max"] = 1.0
		"positive", "nonnegative":
			bounds["min"] = OPEN_BOUND_MARGIN if type == "positive" else 0.0
			bounds["allow_greater"] = true
		"number":
			bounds["min"] = -180.0
			bounds["max"] = 180.0
			bounds["allow_greater"] = true
			bounds["allow_lesser"] = true
	return bounds


## 높이 세 값이 min <= default <= max를 늘 지키도록 나머지 둘을 밀어준다.
## 방금 바꾼 값(changed_field)은 그대로 두고, 높이 외 필드면 기본 높이를 기준으로 맞춘다.
static func reconcile_heights(values: Dictionary, changed_field: String = "default_height_m") -> Dictionary:
	var result: Dictionary = values.duplicate()
	if not (result.has("min_height_m") and result.has("default_height_m") and result.has("max_height_m")):
		return result
	var low: float = result["min_height_m"]
	var initial: float = result["default_height_m"]
	var high: float = result["max_height_m"]
	match changed_field:
		"min_height_m":
			initial = maxf(initial, low)
			high = maxf(high, initial)
		"max_height_m":
			initial = minf(initial, high)
			low = minf(low, initial)
		_:
			low = minf(low, initial)
			high = maxf(high, initial)
	result["min_height_m"] = low
	result["default_height_m"] = initial
	result["max_height_m"] = high
	return result


static func values_from_record(record: Dictionary) -> Dictionary:
	var values: Dictionary = {}
	for field: String in FIELDS:
		values[field] = record[field]
	return values


static func record_from_values(record: Dictionary, values: Dictionary) -> Dictionary:
	var result: Dictionary = record.duplicate(true)
	for field: String in FIELDS:
		if values.has(field):
			result[field] = values[field]
	return result


static func update_document(document: Dictionary, values: Dictionary) -> Dictionary:
	var result: Dictionary = document.duplicate(true)
	for i: int in result.get("cameras", []).size():
		var record: Dictionary = result["cameras"][i]
		if record.get("id") == RECORD_ID:
			result["cameras"][i] = record_from_values(record, values)
	return result


static func serialize(document: Dictionary) -> String:
	# sort_keys=false preserves the file's insertion order, full_precision avoids rounding edits.
	return JSON.stringify(document, "\t", false, true) + "\n"


## Every data file participates, including reference and cross-field constraints.
## Failure deliberately returns no writable text.
## check_original=false는 슬라이더 미리보기용: 원본 검증을 건너뛰어 카탈로그를 한 번만 만든다.
static func prepare_save(sources: Dictionary, values: Dictionary, check_original: bool = true) -> Dictionary:
	var catalog := DataCatalog.new()
	if check_original:
		if not catalog.load_sources(sources):
			return {"errors": catalog.get_errors()}
		if not catalog.has_record(RECORD_ID):
			return {"errors": ["camera.json: camera_topdown 레코드가 없습니다."]}
	var document: Variant = JSON.parse_string(sources.get("camera.json", ""))
	if not document is Dictionary:
		return {"errors": ["camera.json: JSON을 읽을 수 없습니다."]}
	var candidate: String = serialize(update_document(document, values))
	var updated_sources: Dictionary = sources.duplicate()
	updated_sources["camera.json"] = candidate
	if not catalog.load_sources(updated_sources):
		return {"errors": catalog.get_errors()}
	if not catalog.has_record(RECORD_ID):
		return {"errors": ["camera.json: camera_topdown 레코드가 없습니다."]}
	return {"errors": [], "text": candidate, "record": catalog.get_record(RECORD_ID)}
