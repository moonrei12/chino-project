## CREW-006. 보행과 무관한 수평 운동, 충돌 반응과 조작 회복.
class_name CrewImpactModel
extends RefCounted

enum State { FREE, STUMBLE, KNOCKDOWN }

var state: State = State.FREE
var velocity := Vector3.ZERO
var source: StringName
var control: float:
	get: return smoothstep(0.0, 1.0, _recovery)
var tilt: Vector2:
	get: return _tilt * sin(PI * _remaining / _duration) if locked() else Vector2.ZERO

var settings: Dictionary
var _recovery: float = 1.0
var _duration: float = 0.0
var _remaining: float = 0.0
var _tilt := Vector2.ZERO


func locked() -> bool:
	return state != State.FREE


## 폭심과 같은 지점이면 방향을 정할 수 없으므로 위로 밀어낸다.
static func blast_impulse(offset: Vector3, radius: float, peak: float) -> Vector3:
	if radius <= 0.0 or peak <= 0.0:
		return Vector3.ZERO
	var falloff: float = maxf(0.0, 1.0 - offset.length() / radius)
	var direction: Vector3 = Vector3.UP if offset.is_zero_approx() else offset.normalized()
	return direction * (peak * falloff)


## 감쇠 진동의 첫 반주기를 1 → 0으로 맞춘다. 두 끝에서 혼합 속도가 0이다.
static func hit_weight(elapsed: float, duration: float, damping: float) -> float:
	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var drag: float = damping * duration
	var end: float = -exp(-drag)
	var response: float = exp(-drag * t) * (cos(PI * t) + drag / PI * sin(PI * t))
	return inverse_lerp(end, 1.0, response)


## normal은 상대에서 나를 향한다. 정지한 벽을 향해 뛰는 경우는 별도로 처리한다.
func transfer(incoming: Vector3, own: Vector3, normal: Vector3, mass_kg: float, crew: bool) -> Vector3:
	if mass_kg <= 0.0 or incoming.dot(normal) <= 0.0:
		return Vector3.ZERO
	var closing: float = maxf(0.0, (incoming - own).dot(normal))
	var ratio: float = mass_kg / (mass_kg + settings.mass_kg)
	if crew:
		ratio *= settings.crew_transfer
	return normal * minf(closing * ratio, settings.max_push_mps)


func apply_knockback(delta_v: Vector3, cause: StringName) -> void:
	if delta_v.is_zero_approx():
		return
	source = cause
	velocity = (velocity + delta_v.slide(Vector3.UP)).limit_length(settings.max_push_mps)
	_recovery = minf(_recovery, maxf(0.0, 1.0 - delta_v.length() / settings.control_loss_mps))


## 벽 안쪽을 향한 잔여 외력은 매 접촉마다 제거한다. 더 큰 충돌만 진행 중 반응을 교체한다.
func wall_contact(normal: Vector3, speed_into_wall: float, yaw: float) -> StringName:
	var horizontal: Vector3 = normal.slide(Vector3.UP).normalized()
	if velocity.dot(horizontal) < 0.0:
		velocity = velocity.slide(horizontal)
	var down: bool = speed_into_wall >= settings.knockdown_mps
	if speed_into_wall < settings.stumble_mps or state == State.KNOCKDOWN or (locked() and not down):
		return &""
	state = State.KNOCKDOWN if down else State.STUMBLE
	_duration = settings.knockdown_s if down else settings.stumble_s
	_remaining = _duration
	_recovery = 0.0
	var local: Vector3 = horizontal.rotated(Vector3.UP, -yaw)
	_tilt = Vector2(local.z * deg_to_rad(settings.pitch_deg), local.x * deg_to_rad(settings.roll_deg))
	velocity *= 0.0 if down else settings.stumble_retention
	return &"crew_knocked_down" if down else &"crew_stumbled"


func step(dt: float, grounded: bool) -> void:
	if grounded:
		velocity = velocity.move_toward(Vector3.ZERO, settings.friction_mps2 * dt)
	if locked():
		_remaining -= dt
		if _remaining > 0.0:
			return
		dt = -_remaining
		state = State.FREE
	_recovery = minf(1.0, _recovery + dt / settings.recovery_s)
