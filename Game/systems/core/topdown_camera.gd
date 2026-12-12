## CORE-004: 카메라 노드 어댑터. 층별 가림 처리는 WORLD-001에서 구현한다.
extends Camera3D

@export var target: Node3D
@export var camera_data_id: String = "camera_topdown"
## 월드 Y 기준 가림 높이. INF는 제한 없음이며 여기서는 렌더링에 관여하지 않는다.
@export var cutaway_height: float = INF

var _model: TopdownCameraModel
var _focus: Vector3
var _has_focus: bool = false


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
	if _model == null:
		_model = TopdownCameraModel.new(config)
	else:
		_model.configure(config)
	fov = _model.fov_degrees
	_update_camera(0.0)


func _update_camera(delta: float) -> void:
	if _model == null or not is_instance_valid(target):
		return
	if not _has_focus:
		_focus = target.global_position
		_has_focus = true
	else:
		_focus = _model.follow(_focus, target.global_position, delta)
	global_position = _focus + _model.offset()
	global_rotation = _model.rotation()


func _on_zoom_requested(steps: float) -> void:
	if _model == null:
		return
	_model.zoom(steps)
	_update_camera(0.0)
