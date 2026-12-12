## CORE-004/008: 카메라 순수 로직. DataDB에서 검증한 설정을 주입한다.
class_name TopdownCameraModel
extends RefCounted

var height: float
var pitch_radians: float
var yaw_radians: float
var fov_degrees: float
var look_ahead: Vector3 = Vector3.ZERO
var trauma: float = 0.0
var _min_height: float
var _max_height: float
var _zoom_step: float
var _follow_speed: float
var _mouse_max: float
var _mouse_deadzone: float
var _mouse_full_distance: float
var _velocity_factor: float
var _velocity_max: float
var _total_max: float
var _look_ahead_speed: float
var _shake_max_offset: float
var _shake_max_roll: float
var _shake_decay: float
var _shake_frequency: float
var _shake_time: float = 0.0
var _noise := FastNoiseLite.new()


func _init(config: Dictionary) -> void:
	# 렌더 전용 고정 노이즈. 게임플레이 Rng 스트림을 소비하지 않는다.
	_noise.seed = 0
	_noise.frequency = 1.0
	height = config["default_height_m"]
	configure(config)


## 핫 리로드 시 현재 줌은 보존하되 새 범위 안으로 제한한다.
func configure(config: Dictionary) -> void:
	_min_height = config["min_height_m"]
	_max_height = config["max_height_m"]
	_zoom_step = config["zoom_step_m"]
	_follow_speed = config["follow_speed"]
	pitch_radians = deg_to_rad(config["pitch_deg"])
	yaw_radians = deg_to_rad(config["yaw_deg"])
	fov_degrees = config["fov_deg"]
	_mouse_max = config["look_ahead_mouse_max_m"]
	_mouse_deadzone = config["look_ahead_mouse_deadzone_m"]
	_mouse_full_distance = config["look_ahead_mouse_full_distance_m"]
	_velocity_factor = config["look_ahead_velocity_factor"]
	_velocity_max = config["look_ahead_velocity_max_m"]
	_total_max = config["look_ahead_total_max_m"]
	_look_ahead_speed = config["look_ahead_speed"]
	_shake_max_offset = config["shake_max_offset_m"]
	_shake_max_roll = deg_to_rad(config["shake_max_roll_deg"])
	_shake_decay = config["shake_decay_per_s"]
	_shake_frequency = config["shake_frequency_hz"]
	height = clampf(height, _min_height, _max_height)
	look_ahead = look_ahead.limit_length(_total_max)


## 양수는 확대(고도 감소), 음수는 축소. 휠 입력은 delta와 무관하다.
func zoom(steps: float) -> void:
	height = clampf(height - steps * _zoom_step, _min_height, _max_height)


func offset() -> Vector3:
	# 쿼터뷰: 화면 고정 요만큼 Y축으로 돌린 대각선 위치.
	return Basis(Vector3.UP, yaw_radians) * Vector3(0.0, height, height / tan(pitch_radians))


func rotation() -> Vector3:
	return Vector3(-pitch_radians, yaw_radians, 0.0)


## 고정 대상에 대해 프레임을 분할해도 같은 위치에 도달하는 지수 보간.
func follow(current: Vector3, target: Vector3, delta: float) -> Vector3:
	var weight: float = 1.0 - exp(-_follow_speed * maxf(delta, 0.0))
	return current.lerp(target, weight)


## 지면(XZ)에서만 앞당긴다. null 마우스는 이동 속도 성분에 영향을 주지 않는다.
func look_ahead_offset(tank_pos: Vector3, mouse_pos_or_null: Variant, velocity: Vector3) -> Vector3:
	var mouse_offset := Vector3.ZERO
	if mouse_pos_or_null is Vector3:
		var direction: Vector3 = mouse_pos_or_null - tank_pos
		direction.y = 0.0
		var amount: float = clampf((direction.length() - _mouse_deadzone) / (_mouse_full_distance - _mouse_deadzone), 0.0, 1.0)
		mouse_offset = direction.normalized() * _mouse_max * amount
	var velocity_offset := Vector3(velocity.x, 0.0, velocity.z) * _velocity_factor
	return (mouse_offset + velocity_offset.limit_length(_velocity_max)).limit_length(_total_max)


## 추적과 앞당김은 독립적으로 보간한다. 반환하는 focus에는 앞당김/흔들림이 없다.
func step(focus: Vector3, tank_pos: Vector3, mouse_pos_or_null: Variant, velocity: Vector3, delta: float) -> Vector3:
	var elapsed: float = maxf(delta, 0.0)
	var desired: Vector3 = look_ahead_offset(tank_pos, mouse_pos_or_null, velocity)
	look_ahead = look_ahead.lerp(desired, 1.0 - exp(-_look_ahead_speed * elapsed))
	trauma = maxf(trauma - _shake_decay * elapsed, 0.0)
	_shake_time += elapsed
	return follow(focus, tank_pos, elapsed)


func shake(strength: float) -> void:
	trauma = clampf(trauma + maxf(strength, 0.0), 0.0, 1.0)


## 서로 다른 노이즈 채널을 읽고 최대 이동 길이를 보장한다.
func shake_offset() -> Vector3:
	if trauma == 0.0:
		return Vector3.ZERO
	var phase: float = _shake_time * _shake_frequency
	var noise := Vector3(_noise.get_noise_2d(phase, 0.0), _noise.get_noise_2d(phase, 1.0), _noise.get_noise_2d(phase, 2.0))
	return noise.limit_length() * _shake_max_offset * trauma * trauma


func shake_roll() -> float:
	if trauma == 0.0 or _shake_max_roll == 0.0:
		return 0.0
	return _noise.get_noise_2d(_shake_time * _shake_frequency, 3.0) * _shake_max_roll * trauma * trauma
