## CREW-006 하차 승무원. 명령 주체는 set_intent()만 호출한다.
class_name CrewLocomotion
extends CharacterBody3D

const Gait = CrewLocomotionModel.Gait

@export var crew_id: String
@export var locomotion_id: String = "crew_locomotion_default"
@export var animation: CrewLocomotionAnimation

var model: CrewLocomotionModel
var _direction := Vector3.ZERO
var _request: Gait = Gait.IDLE
var _gravity: float
var _last_floor_y: float = -INF


## 승무원 생성 전에 트리거를 붙이려면 분대 초기화 시 먼저 호출할 수 있다.
static func register_events(bus: GameEventBus) -> void:
	bus.register_type(&"gait_changed", ["crew_id", "from_gait", "gait"])
	bus.register_type(&"sharp_turn", ["crew_id", "gait"])
	for type: StringName in [&"sprint_started", &"sprint_stopped", &"pivot", &"stopped"]:
		bus.register_type(type, ["crew_id"])


func _ready() -> void:
	register_events(Events.bus)
	if not Effects.engine.has_owner(crew_id):
		Effects.engine.add_owner(crew_id)
	DataDB.data_reloaded.connect(_configure)
	Effects.engine.modifiers_changed.connect(_update_effects)
	floor_constant_speed = true
	_configure()


func _configure() -> void:
	var config: Dictionary = DataDB.get_record(locomotion_id)
	if config.is_empty():
		push_error("CrewLocomotion: missing " + locomotion_id)
		set_physics_process(false)
		return
	set_physics_process(true)
	if model == null:
		model = CrewLocomotionModel.new(config, global_rotation.y)
	else:
		model.configure(config)
	_update_effects(crew_id)
	floor_snap_length = config.floor_snap_m
	_gravity = config.gravity_mps2
	if animation:
		animation.configure(model, config)


func _update_effects(owner_id: String) -> void:
	if owner_id == crew_id and model != null:
		model.update_effects(Effects.engine, crew_id)


func set_intent(direction: Vector3, request: Gait) -> void:
	_direction = direction
	_request = request


func _physics_process(delta: float) -> void:
	var grounded: bool = is_on_floor()
	model.step(_direction, _request, delta, get_floor_normal() if grounded else Vector3.UP)
	global_rotation.y = model.yaw
	var vertical: float = 0.0 if grounded else velocity.y - _gravity * delta
	velocity = model.displacement / delta
	velocity.y = vertical
	move_and_slide()
	_snap_down()
	# 경사면 거리 포함. 계단을 내려갈 때 생긴 수직 스냅은 보폭에서 제외한다.
	var actual: Vector3 = get_real_velocity()
	var surface: Vector3 = actual.slide(get_floor_normal()) if is_on_floor() else Vector3.ZERO
	model.match_ground_speed(surface.length(), is_on_wall() and is_on_floor())
	if animation:
		animation.update_pose(model, actual, delta)
	for event: Dictionary in model.events:
		var payload: Dictionary = event.duplicate()
		payload.erase("type")
		payload.crew_id = crew_id
		Events.emit_event(event.type, payload)


## 캡슐이 계단 모서리에 걸리면 첫 스냅의 법선이 벽을 가리킬 수 있다.
## 마지막 접지 높이에서 허용한 깊이 안에 바닥이 있는 동안만 재시도한다.
func _snap_down() -> void:
	if not is_on_floor() and velocity.y <= 0.0:
		var drop: float = _last_floor_y - global_position.y
		if drop >= 0.0 and drop < floor_snap_length:
			var hit := KinematicCollision3D.new()
			if test_move(global_transform, Vector3.DOWN * (floor_snap_length - drop), hit) \
					and hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
				apply_floor_snap()
	if is_on_floor():
		_last_floor_y = global_position.y
