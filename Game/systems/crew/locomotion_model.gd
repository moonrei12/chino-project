## CREW-006. 월드 -Z 전방, +Y 축 yaw와 좌회전이 양수. 각도 출력은 rad.
## Daniel Holden, Spring-It-On! (임계 감쇠 해), Glenn Fiedler, Fix Your Timestep!
class_name CrewLocomotionModel
extends RefCounted

enum Gait { IDLE, WALK, RUN, SPRINT }
enum Phase { MOVE, BRAKE, PIVOT }

const CLIPS: Array[String] = ["idle", "walk", "run", "sprint"]

var impact := CrewImpactModel.new()
var velocity: Vector3:
	get: return Vector3.FORWARD.rotated(Vector3.UP, yaw) * speed + impact.velocity
var displacement := Vector3.ZERO
var drift := Vector3.ZERO
var speed: float = 0.0
var yaw: float = 0.0
var yaw_rate: float = 0.0
var gait: Gait = Gait.IDLE
var phase: Phase = Phase.MOVE
var lean_forward: float = 0.0
var lean_side: float = 0.0
var weights := Vector4(1, 0, 0, 0)
var ground_speed: float = 0.0
var playback_speed: float = 1.0
var events: Array[Dictionary] = []

var _config: Dictionary
var _speeds := Vector4.ZERO
var _clip_speeds := Vector4.ZERO
var _turn_limits := Vector4.ZERO
var _durations := Vector4.ONE
var _move_scale := Vector4.ONE
var _accel_scale := Vector4.ONE
var _turn_scale: float = 1.0
var _lean_rate := Vector2.ZERO


func _init(config: Dictionary, start_yaw: float = 0.0) -> void:
	yaw = start_yaw
	configure(config)


func configure(config: Dictionary) -> void:
	_config = config
	impact.settings = config.impact
	_turn_limits.x = deg_to_rad(config.in_place_dps)
	for i: int in range(Gait.WALK, Gait.SPRINT + 1):
		var row: Dictionary = config[CLIPS[i]]
		_speeds[i] = row.max_speed_mps
		_clip_speeds[i] = row.clip_speed_mps
		_turn_limits[i] = deg_to_rad(row.turn_rate_dps)


## 상태와 지형은 기존 소유자의 문맥에 두고, 두 배율은 CREW-005에서 다른 효과와 합산한다.
func condition_effects() -> Array[Dictionary]:
	var effects: Array[Dictionary] = []
	for tag: String in ["injured", "loaded", "rubble", "water"]:
		var field: String = "states" if tag in ["injured", "loaded"] else "location_tags"
		for key: String in ["move", "crew_accel"]:
			effects.append({"id": tag + "_" + key, "kind": "modifier", "key": key,
				"value": _config.conditions[tag][key], "when": {field: [tag]}})
	return effects


## 출처 변경 시에만 다시 계산한다. 원본 클립과 선회 곡선의 속도 축은 바꾸지 않는다.
func update_effects(engine: EffectEngine, crew_id: String) -> void:
	for i: int in range(Gait.WALK, Gait.SPRINT + 1):
		var context: Dictionary = {"subtype": CLIPS[i]}
		_move_scale[i] = maxf(0.0, engine.apply(crew_id, "move", 1.0, context))
		_accel_scale[i] = maxf(0.0, engine.apply(crew_id, "crew_accel", 1.0, context))
	_turn_scale = maxf(0.0, engine.apply(crew_id, "crew_turn_rate", 1.0))


func set_clip_durations(durations: Vector4) -> void:
	_durations = durations


func turn_limit(at_speed: float) -> float:
	return _blend(at_speed).dot(_turn_limits) * _turn_scale


func stopping_distance() -> float:
	if gait == Gait.IDLE:
		return 0.0
	return speed * speed / (2.0 * _config[CLIPS[gait]].decel_mps2)


## velocity는 끝 순간의 속도, displacement는 틱 전체 변위다. events는 한 호출 동안만 유지한다.
func step(direction: Vector3, request: Gait, delta: float, normal: Vector3 = Vector3.UP, grounded: bool = true) -> void:
	events.clear()
	displacement = Vector3.ZERO
	drift = Vector3.ZERO
	if delta <= 0.0:
		return
	direction.y = 0.0
	if direction.is_zero_approx() or _move_scale[request] == 0.0 or _accel_scale[request] == 0.0:
		request = Gait.IDLE
	var target: float = yaw if request == Gait.IDLE else atan2(-direction.x, -direction.z)
	var count: int = ceili(delta / _config.max_step_s)
	var dt: float = delta / count
	for i: int in count:
		var old_drift: Vector3 = impact.velocity
		_integrate(target, request, normal, dt)
		impact.step(dt, grounded)
		drift += (old_drift + impact.velocity) * (0.5 * dt)
	displacement += drift
	match_ground_speed(speed)


func _integrate(target: float, request: Gait, normal: Vector3, dt: float) -> void:
	if impact.locked():
		request = Gait.IDLE
	var error: float = angle_difference(yaw, target)
	var angle: float = absf(error)
	if request == Gait.IDLE:
		phase = Phase.MOVE
	elif phase == Phase.BRAKE and angle < deg_to_rad(_config.start_turn_deg):
		phase = Phase.MOVE
	elif phase == Phase.MOVE:
		if speed > 0.0 and angle >= deg_to_rad(_config.pivot_deg):
			phase = Phase.BRAKE
			events.append({"type": &"sharp_turn", "gait": CLIPS[gait]})
		elif speed == 0.0 and angle >= deg_to_rad(_config.start_turn_deg):
			_begin_pivot()

	var moving: bool = request != Gait.IDLE and phase == Phase.MOVE
	if moving:
		_change_gait(request)
	var old_velocity: Vector3 = velocity - impact.velocity
	var old_speed: float = speed
	var turning: bool = request != Gait.IDLE and phase != Phase.BRAKE
	_steer(error, turning, dt)
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	if gait != Gait.IDLE:
		var row: Dictionary = _config[CLIPS[gait]]
		var goal: float = 0.0
		if moving:
			# 경사면 위 이동 방향의 수직 성분은 sin(경사각)이다.
			var rise: float = forward.slide(normal).normalized().y
			var gain: float = _config.uphill_gain if rise > 0.0 else _config.downhill_gain
			goal = row.max_speed_mps * _move_scale[gait] * (1.0 - gain * rise)
		var limit: float = row.accel_mps2 * _accel_scale[gait] if goal > speed else row.decel_mps2
		var authority: float = 1.0 if impact.locked() else impact.control
		speed = move_toward(speed, goal, limit * authority * dt)
	displacement += (old_velocity + forward * speed) * (0.5 * dt)
	_lean((speed - old_speed) / dt, dt)
	if phase == Phase.PIVOT and is_zero_approx(angle_difference(yaw, target)):
		phase = Phase.MOVE
	if speed == 0.0 and gait != Gait.IDLE and not moving:
		_change_gait(Gait.IDLE)
		if phase == Phase.BRAKE:
			_begin_pivot()
		else:
			events.append({"type": &"stopped"})


func _begin_pivot() -> void:
	_change_gait(Gait.IDLE)
	phase = Phase.PIVOT
	events.append({"type": &"pivot"})


func _change_gait(next: Gait) -> void:
	if gait == next:
		return
	events.append({"type": &"gait_changed", "from_gait": CLIPS[gait], "gait": CLIPS[next]})
	if gait == Gait.SPRINT:
		events.append({"type": &"sprint_stopped"})
	if next == Gait.SPRINT:
		events.append({"type": &"sprint_started"})
	gait = next


## 남은 각도 내에 각속도를 0으로 줄일 수 있도록 ω² ≤ 2αθ.
func _steer(error: float, turning: bool, dt: float) -> void:
	var limit: float = turn_limit(speed) * impact.control
	var accel: float = limit / _config.turn_ramp_s
	var goal: float = signf(error) * minf(limit, sqrt(2.0 * accel * absf(error))) if turning else 0.0
	yaw_rate = clampf(move_toward(yaw_rate, goal, accel * dt), -limit, limit)
	var change: float = yaw_rate * dt
	if turning and change * error >= 0.0 and absf(change) >= absf(error):
		change = error
		yaw_rate = 0.0
	yaw = wrapf(yaw + change, -PI, PI)


func _lean(accel: float, dt: float) -> void:
	var settings: Dictionary = _config.lean
	var gravity: float = _config.gravity_mps2
	var pitch: float = deg_to_rad(settings.forward_limit_deg)
	var roll: float = deg_to_rad(settings.side_limit_deg)
	var target := Vector2(
		clampf(atan(accel / gravity) * settings.forward_gain, -pitch, pitch),
		clampf(atan(speed * yaw_rate / gravity) * settings.side_gain, -roll, roll))
	# 임계 감쇠 스프링 해. (1 + k*t) exp(-k*t) = 1/2 일 때 k*t ≈ 1.67835.
	var decay := Vector2(1.67834699 / settings.forward_half_life_s, 1.67834699 / settings.side_half_life_s)
	var factor := Vector2(exp(-decay.x * dt), exp(-decay.y * dt))
	var offset: Vector2 = Vector2(lean_forward, lean_side) - target
	var j: Vector2 = (_lean_rate + decay * offset) * dt
	var result: Vector2 = target + (offset + j) * factor
	_lean_rate = (_lean_rate - decay * j) * factor
	lean_forward = clampf(result.x, -pitch, pitch)
	lean_side = clampf(result.y, -roll, roll)


## move_and_slide()가 속도를 바꾸기 전 법선 진입 속도를 쓴다.
func hit_wall(incoming: Vector3, normal: Vector3) -> void:
	var into: float = -incoming.dot(normal)
	var event: StringName = impact.wall_contact(normal, into, yaw)
	if event == &"":
		return
	speed *= 0.0 if impact.state == CrewImpactModel.State.KNOCKDOWN else _config.impact.stumble_retention
	yaw_rate = 0.0
	phase = Phase.MOVE
	events.append({"type": event, "normal": normal, "speed_mps": into})


## 충돌 후에는 실제 이동 거리로 재평가한다. 순환 동기화 시 보폭과 주기를 각각 혼합한다.
func match_ground_speed(measured: float, against_wall: bool = false) -> void:
	ground_speed = maxf(0.0, measured)
	# 벽에 완전히 막힌 뒤에는 반전 명령에 가상의 제동 거리가 생기지 않게 한다.
	if against_wall and is_zero_approx(ground_speed):
		speed = 0.0
	weights = _blend(ground_speed)
	var clip_speed: float = weights.dot(_clip_speeds * _durations) / weights.dot(_durations)
	playback_speed = ground_speed / clip_speed if clip_speed > 0.0 else 1.0


func _blend(value: float) -> Vector4:
	var result := Vector4.ZERO
	for i: int in range(Gait.WALK, Gait.SPRINT + 1):
		if value < _speeds[i]:
			result[i] = inverse_lerp(_speeds[i - 1], _speeds[i], maxf(0.0, value))
			result[i - 1] = 1.0 - result[i]
			return result
	result.w = 1.0
	return result
