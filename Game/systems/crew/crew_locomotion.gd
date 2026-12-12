## CREW-006 하차 승무원. 입력과 충격량은 월드 좌표계로 받는다.
class_name CrewLocomotion
extends CharacterBody3D

const Gait = CrewLocomotionModel.Gait
const INCOMING: Array[StringName] = [&"explosion", &"crew_hit", &"crew_died"]
const CONDITION_SOURCE := "crew_locomotion_conditions"

@export var crew_id: String
@export var locomotion_id: String = "crew_locomotion_default"
@export var animation: CrewLocomotionAnimation

@onready var _contacts: ShapeCast3D = $Contacts
@onready var _capsule: CollisionShape3D = $Collision

var model: CrewLocomotionModel
var is_dead: bool = false
var _direction := Vector3.ZERO
var _request: Gait = Gait.IDLE
var _gravity: float
var _last_floor_y: float = -INF
var _nearby_velocities: Dictionary[int, Vector3] = {}


## 승무원 생성 전에 트리거를 붙이려면 분대 초기화 시 먼저 호출할 수 있다.
static func register_events(bus: GameEventBus) -> void:
	bus.register_type(&"explosion", ["position", "radius_m", "impulse"])
	bus.register_type(&"crew_hit", ["crew_id", "impulse"])
	for type: StringName in [&"crew_stumbled", &"crew_knocked_down"]:
		bus.register_type(type, ["crew_id", "normal", "speed_mps"])
	bus.register_type(&"gait_changed", ["crew_id", "from_gait", "gait"])
	bus.register_type(&"sharp_turn", ["crew_id", "gait"])
	for type: StringName in [&"sprint_started", &"sprint_stopped", &"pivot", &"stopped"]:
		bus.register_type(type, ["crew_id"])


func _ready() -> void:
	register_events(Events.bus)
	for type: StringName in INCOMING:
		Events.subscribe(type, _on_event)
	if not Effects.engine.has_owner(crew_id):
		Effects.engine.add_owner(crew_id)
	DataDB.data_reloaded.connect(_configure)
	Effects.engine.modifiers_changed.connect(_update_effects)
	floor_constant_speed = true
	_configure()


func _exit_tree() -> void:
	for type: StringName in INCOMING:
		Events.unsubscribe(type, _on_event)
	Effects.engine.remove_source(crew_id, CONDITION_SOURCE)


func _configure() -> void:
	if is_dead:
		return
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
	Effects.engine.add_source(crew_id, CONDITION_SOURCE, "innate", model.condition_effects())
	floor_snap_length = config.floor_snap_m
	_gravity = config.gravity_mps2
	var probe: CapsuleShape3D = _capsule.shape.duplicate()
	probe.height += 2.0 * config.impact.contact_margin_m
	probe.radius += config.impact.contact_margin_m
	_contacts.position = _capsule.position
	_contacts.shape = probe
	_contacts.collision_mask = collision_mask
	if animation:
		animation.configure(model, config)


func _update_effects(owner_id: String) -> void:
	if owner_id == crew_id and model != null:
		model.update_effects(Effects.engine, crew_id)


func set_intent(direction: Vector3, request: Gait) -> void:
	_direction = direction
	_request = request


## N·s. 질량에 따른 속도 변화는 보행 가속 상한과 독립적이다.
func apply_impulse(dir_force: Vector3, source: StringName) -> void:
	apply_knockback(dir_force / model.impact.settings.mass_kg, source)


## m/s. 수직 성분은 CharacterBody3D의 중력 경로로 보낸다.
func apply_knockback(delta_v: Vector3, source: StringName = &"knockback") -> void:
	if is_dead or delta_v.is_zero_approx():
		return
	var before: Vector3 = model.impact.velocity
	model.impact.apply_knockback(delta_v, source)
	velocity += model.impact.velocity - before
	if delta_v.y != 0.0:
		var cap: float = model.impact.settings.max_push_mps
		velocity.y = clampf(velocity.y + delta_v.y, -cap, cap)


func _on_event(type: StringName, payload: Dictionary) -> void:
	if is_dead or (type != &"explosion" and payload.crew_id != crew_id):
		return
	match type:
		&"explosion":
			apply_impulse(CrewImpactModel.blast_impulse(global_position - payload.position,
				payload.radius_m, payload.impulse), &"explosion")
		&"crew_hit":
			apply_impulse(payload.impulse, payload.get("source", &"shot"))
			if animation:
				animation.ragdoll.hit(payload.get("bone", &"UpperChest"), payload.impulse, velocity)
		&"crew_died":
			is_dead = true
			set_physics_process(false)
			var world_mask: int = collision_mask
			collision_mask = 0
			collision_layer = 0
			_capsule.set_deferred("disabled", true)
			if animation:
				animation.collapse(velocity, world_mask)


func _physics_process(delta: float) -> void:
	_receive_pushes(delta)
	var grounded: bool = is_on_floor() and velocity.y <= 0.0
	model.step(_direction, _request, delta, get_floor_normal() if grounded else Vector3.UP, grounded)
	global_rotation.y = model.yaw
	var vertical: float = 0.0 if grounded else velocity.y - _gravity * delta
	velocity = model.displacement / delta
	velocity.y = vertical
	var incoming: Vector3 = velocity
	move_and_slide()
	var drift: Vector3 = model.drift / delta
	if is_on_wall():
		drift = _resolve_walls(incoming, drift)
	_snap_down()
	# 경사면 거리 포함. 외력에 의한 미끄러짐과 계단을 내려갈 때의 수직 스냅은 보폭에서 제외한다.
	var actual: Vector3 = get_real_velocity()
	var surface: Vector3 = (actual - drift).slide(get_floor_normal()) if is_on_floor() else Vector3.ZERO
	model.match_ground_speed(surface.length(), is_on_wall() and is_on_floor())
	if animation:
		animation.update_pose(model, actual, delta)
	for event: Dictionary in model.events:
		var payload: Dictionary = event.duplicate()
		payload.erase("type")
		payload.crew_id = crew_id
		Events.emit_event(event.type, payload)


func _resolve_walls(incoming: Vector3, drift: Vector3) -> Vector3:
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		for j: int in hit.get_collision_count():
			var normal: Vector3 = hit.get_normal(j)
			if absf(normal.y) >= cos(floor_max_angle):
				continue
			var horizontal: Vector3 = normal.slide(Vector3.UP).normalized()
			if drift.dot(horizontal) < 0.0:
				drift = drift.slide(horizontal)
			if not hit.get_collider(j) is CrewLocomotion:
				model.hit_wall(incoming, normal)
	return drift


## 서 있는 승무원의 move_and_slide()에는 상대가 먼저 멈춘 접촉이 잡히지 않는다.
## 다음 한 틱 안에 캡슐에 도달하는 물체만 골라 충돌 전 상대 속도를 사용한다.
func _receive_pushes(delta: float) -> void:
	_contacts.force_shapecast_update()
	var observed: Dictionary[int, Vector3] = {}
	for i: int in _contacts.get_collision_count():
		var body: Object = _contacts.get_collider(i)
		if not (body is RigidBody3D or body is CharacterBody3D):
			continue
		var normal: Vector3 = _contacts.get_collision_normal(i)
		if absf(normal.y) >= cos(floor_max_angle):
			continue
		normal = normal.slide(Vector3.UP).normalized()
		var incoming: Vector3 = body.linear_velocity if body is RigidBody3D else body.velocity
		if body is CharacterBody3D:
			# 상대가 이 틱에 먼저 move_and_slide()를 끝냈을 수 있다.
			var id: int = body.get_instance_id()
			observed[id] = incoming
			if body.is_on_wall() and incoming.dot(normal) <= 0.0:
				incoming = _nearby_velocities.get(id, body.get_real_velocity())
		var gap: float = (_contacts.global_position - _contacts.get_collision_point(i)).dot(normal) - _capsule.shape.radius
		if gap > safe_margin + (incoming - model.velocity).dot(normal) * delta:
			continue
		var mass: float = model.impact.settings.mass_kg
		var source: StringName = &"character"
		if body is RigidBody3D:
			mass = body.mass
			source = &"rigid_body"
		elif body is CrewLocomotion:
			mass = body.model.impact.settings.mass_kg
			source = &"crew"
		elif body.get("tank_id") != null:
			mass = DataDB.get_record(body.tank_id).get("mass_kg", mass)
			source = &"tank"
		elif body.get("mass_kg") != null:
			mass = body.mass_kg
		var push: Vector3 = model.impact.transfer(incoming, model.velocity, normal, mass, body is CrewLocomotion)
		var before: Vector3 = model.impact.velocity
		apply_knockback(push, source)
		if body is RigidBody3D and not push.is_zero_approx():
			body.apply_central_impulse((before - model.impact.velocity) * model.impact.settings.mass_kg)
	_nearby_velocities = observed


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
