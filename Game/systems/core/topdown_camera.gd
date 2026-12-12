## CORE-004/009: 카메라 노드 어댑터. 층별 가림 처리는 WORLD-001에서 구현한다.
extends Camera3D

@export var target: Node3D
@export var camera_data_id: String = "camera_topdown"
## 월드 Y 기준 가림 높이. INF는 제한 없음이며 여기서는 렌더링에 관여하지 않는다.
@export var cutaway_height: float = INF

var _model: TopdownCameraModel
var _focus: Vector3
var _has_focus: bool = false
var _tracked_target: Node3D
var _previous_position: Vector3
var _weapons: Node
var _fire_callback: Callable
var _fire_shake_strength: float


func _ready() -> void:
	DataDB.data_reloaded.connect(_reload_config)
	InputRouter.zoom_requested.connect(_on_zoom_requested)
	_reload_config()
	_update_camera(0.0)


func _process(delta: float) -> void:
	_update_camera(delta)


func _reload_config() -> void:
	var config: Dictionary = DataDB.get_record(camera_data_id)
	if config.is_empty():
		push_error("TopdownCamera: missing camera data " + camera_data_id)
		return
	apply_config(config, false)


## 검증된 레코드만 전달한다. 디버그 높이 변경은 현재 줌에도 즉시 적용한다.
func apply_config(config: Dictionary, reset_height: bool = true) -> void:
	if _model == null:
		_model = TopdownCameraModel.new(config)
	else:
		_model.configure(config)
	if reset_height:
		_model.height = config["default_height_m"]
	_fire_shake_strength = config["fire_shake_strength"]
	fov = _model.fov_degrees
	_update_camera(0.0)


func _update_camera(delta: float) -> void:
	_sync_weapons()
	if _model == null or not is_instance_valid(target):
		return
	if not is_instance_valid(_tracked_target) or _tracked_target != target:
		_tracked_target = target
		_has_focus = false
		_model.look_ahead = Vector3.ZERO
	if not _has_focus:
		_focus = target.global_position
		_previous_position = target.global_position
		_has_focus = true
	var velocity := Vector3.ZERO
	if target is CharacterBody3D:
		velocity = target.velocity
	elif target is RigidBody3D:
		velocity = target.linear_velocity
	elif delta > 0.0:
		velocity = (target.global_position - _previous_position) / delta
	# 휠/리로드의 delta=0 갱신은 다음 프레임의 위치 차분을 소비하지 않는다.
	if delta > 0.0:
		_previous_position = target.global_position
	var mouse_pos: Variant = null
	var viewport: Viewport = get_viewport()
	if DisplayServer.get_name() != "headless" and viewport.get_window().has_focus() and viewport.get_visible_rect().has_point(viewport.get_mouse_position()):
		mouse_pos = InputRouter.mouse_ground_position()
	_focus = _model.step(_focus, target.global_position, mouse_pos, velocity, delta)
	global_position = _focus + _model.look_ahead + _model.offset() + _model.shake_offset()
	global_rotation = _model.rotation() + Vector3(0.0, 0.0, _model.shake_roll())


func shake(strength: float) -> void:
	if _model != null:
		_model.shake(strength)


## TANK-003에 직접 의존하지 않는다. 대상/Weapons가 교체되면 이전 연결을 해제한다.
func _sync_weapons() -> void:
	var candidate: Node = target.get_node_or_null("Weapons") if is_instance_valid(target) else null
	if candidate == _weapons and is_instance_valid(_weapons):
		return
	if is_instance_valid(_weapons) and _weapons.is_connected(&"main_fired", _fire_callback):
		_weapons.disconnect(&"main_fired", _fire_callback)
	_weapons = null
	if candidate == null or not candidate.has_signal(&"main_fired"):
		return
	_weapons = candidate
	# 발사 정보 인수가 추가되더라도 카메라는 그 내용을 필요로 하지 않는다.
	for signal_info: Dictionary in _weapons.get_signal_list():
		if signal_info["name"] == &"main_fired":
			var arg_count: int = signal_info["args"].size()
			# unbind(0)은 오류이므로 인수 없는 시그널(TANK-003 main_fired)은 그대로 연결한다.
			_fire_callback = _on_main_fired.unbind(arg_count) if arg_count > 0 else Callable(self, &"_on_main_fired")
			break
	_weapons.connect(&"main_fired", _fire_callback)


func _on_main_fired() -> void:
	shake(_fire_shake_strength)


func _on_zoom_requested(steps: float) -> void:
	if _model == null:
		return
	_model.zoom(steps)
	_update_camera(0.0)
