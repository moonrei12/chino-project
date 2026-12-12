## CORE-004: 카메라 수학. DataDB에서 검증한 설정을 주입한다.
class_name TopdownCameraModel
extends RefCounted

var height: float
var pitch_radians: float
var fov_degrees: float
var _min_height: float
var _max_height: float
var _zoom_step: float
var _follow_speed: float


func _init(config: Dictionary) -> void:
	height = config["default_height_m"]
	configure(config)


## 핫 리로드 시 현재 줌은 보존하되 새 범위 안으로 제한한다.
func configure(config: Dictionary) -> void:
	_min_height = config["min_height_m"]
	_max_height = config["max_height_m"]
	_zoom_step = config["zoom_step_m"]
	_follow_speed = config["follow_speed"]
	pitch_radians = deg_to_rad(config["pitch_deg"])
	fov_degrees = config["fov_deg"]
	height = clampf(height, _min_height, _max_height)


## 양수는 확대(고도 감소), 음수는 축소. 휠 입력은 delta와 무관하다.
func zoom(steps: float) -> void:
	height = clampf(height - steps * _zoom_step, _min_height, _max_height)


func offset() -> Vector3:
	return Vector3(0.0, height, height / tan(pitch_radians))


func rotation() -> Vector3:
	return Vector3(-pitch_radians, 0.0, 0.0)


## 고정 대상에 대해 프레임을 분할해도 같은 위치에 도달하는 지수 보간.
func follow(current: Vector3, target: Vector3, delta: float) -> Vector3:
	var weight: float = 1.0 - exp(-_follow_speed * maxf(delta, 0.0))
	return current.lerp(target, weight)
