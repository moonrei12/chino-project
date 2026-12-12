## CREW-006 전용 입력·계측. 우클릭은 CORE-003, 연속 보행 키는 시험 씬에만 둔다.
extends Node3D

const Gait = CrewLocomotionModel.Gait

@onready var _actor: CrewLocomotion = $Officer
@onready var _target: MeshInstance3D = $Target
@onready var _stats: Label = $Overlay/Panel/Rows/Stats

var _last_ankle := Vector3.ZERO
var _last_foot: int = -1
var _slide: float = 0.0
var _contact_height: float
var _arrival_radius: float


func _ready() -> void:
	if GameState.state() != GameState.State.RUN:
		GameState.start_run()
	InputRouter.set_mode(InputMode.Mode.SQUAD)
	InputRouter.squad_move_requested.connect(_move_to)
	_actor.animation.skeleton.skeleton_updated.connect(_measure_slide)
	DataDB.data_reloaded.connect(_load_settings)
	_load_settings()


func _load_settings() -> void:
	var config: Dictionary = DataDB.get_record(_actor.locomotion_id)
	_contact_height = config.contact_height_m
	_arrival_radius = config.arrival_radius_m


func _move_to(point: Vector3) -> void:
	_target.global_position = point
	_target.show()


func _physics_process(_delta: float) -> void:
	if InputRouter.mode() != InputMode.Mode.SQUAD:
		_target.hide()
		_actor.set_intent(Vector3.ZERO, Gait.IDLE)
		return
	var axes: Vector2 = Input.get_vector("tank_left", "tank_right", "tank_forward", "tank_back")
	var direction := Vector3(axes.x, 0, axes.y)
	if not direction.is_zero_approx():
		_target.hide()
	elif _target.visible:
		direction = _target.global_position - _actor.global_position
		direction.y = 0.0
		if direction.length() <= _arrival_radius + _actor.model.stopping_distance():
			direction = Vector3.ZERO
			_target.hide()
	var gait: Gait = Gait.RUN
	if Input.is_physical_key_pressed(KEY_CTRL):
		gait = Gait.WALK
	elif Input.is_physical_key_pressed(KEY_SHIFT):
		gait = Gait.SPRINT
	_actor.set_intent(direction, gait)


## 혼합 속도와 재생 배율의 차이는 항상 거의 0이다. 보정이 끝난 발목의 실제 월드 이동을 측정한다.
func _measure_slide() -> void:
	var skeleton: Skeleton3D = _actor.animation.skeleton
	var left: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("LeftFoot")).origin
	var right: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("RightFoot")).origin
	var foot: int = 0 if left.y <= right.y else 1
	var ankle: Vector3 = skeleton.to_global(left if foot == 0 else right)
	if not _actor.is_on_floor() or ankle.y - _actor.global_position.y > _contact_height:
		foot = -1
	_slide = 0.0
	if foot != -1 and foot == _last_foot:
		var drift: Vector3 = ankle - _last_ankle
		_slide = Vector2(drift.x, drift.z).length() / get_physics_process_delta_time()
	_last_ankle = ankle
	_last_foot = foot


func _process(_delta: float) -> void:
	var m: CrewLocomotionModel = _actor.model
	var w: Vector4 = m.weights
	_stats.text = ("%s   /   %s     %.2f m/s     %+.0f°/s\n" % [
		CrewLocomotionModel.CLIPS[m.gait].to_upper(), CrewLocomotionModel.Phase.keys()[m.phase],
		m.ground_speed, rad_to_deg(m.yaw_rate)]
		+ "Pitch  %+.1f°     Lean  %+.1f°     Play  %.2f×\n" % [
			rad_to_deg(m.lean_forward), rad_to_deg(m.lean_side), m.playback_speed]
		+ "Idle %.2f   Walk %.2f   Run %.2f   Sprint %.2f\n" % [w.x, w.y, w.z, w.w]
		+ "Foot slide ≈ %.2f m/s     Stop %.2f m" % [_slide, m.stopping_distance()])
