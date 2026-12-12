## TANK-003: timers, recoil and dispersion, independent of the scene tree.
class_name GunModel
extends RefCounted

var reload_remaining: float = 0.0
var recoil_offset: float = 0.0
var coax_remaining: float = 0.0
var dispersion_deg: float = 0.0
var reload_progress: float:
	get:
		return 1.0 - clampf(reload_remaining / _reload_span(), 0.0, 1.0)
var _main: Dictionary
var _coax: Dictionary
var _fire_control: Dictionary
var _recoil_time: float = INF


func _init(main: Dictionary, coax: Dictionary, fire_control: Dictionary) -> void:
	configure(main, coax, fire_control)
	dispersion_deg = _fire_control["stationary_cone_deg"]


func configure(main: Dictionary, coax: Dictionary, fire_control: Dictionary) -> void:
	_main = main.duplicate(true)
	_coax = coax.duplicate(true)
	_fire_control = fire_control.duplicate(true)


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	reload_remaining = maxf(0.0, reload_remaining - delta)
	if is_zero_approx(reload_remaining):
		reload_remaining = 0.0
	_recoil_time += delta
	recoil_offset = recoil_at(_recoil_time)


func try_fire_main() -> bool:
	if reload_remaining > 0.0:
		return false
	reload_remaining = _reload_span()
	_recoil_time = 0.0
	# Original launch pose is distinct from the continuous curve at t=0.
	recoil_offset = _main["recoil_m"] * _main["recoil_initial_ratio"]
	return true


func recoil_at(time: float) -> float:
	var cycle: float = _main["recoil_cycle_s"]
	var kick: float = minf(_main["recoil_kick_s"], cycle * _main["recoil_kick_cycle_ratio"])
	if time < 0.0 or time >= cycle:
		return 0.0
	if time < kick:
		return _main["recoil_m"] * (1.0 - pow(1.0 - time / kick, 3.0))
	return _main["recoil_m"] * (1.0 - smoothstep(0.0, 1.0, (time - kick) / (cycle - kick)))


## Integrate held fire over [now, now + delta), retaining fractional cooldown.
## Release discards overdue shots; repressing cannot bypass the remaining delay.
func step_coax(pressed: bool, delta: float) -> int:
	if delta <= 0.0:
		return 0
	if not pressed:
		coax_remaining = maxf(0.0, coax_remaining - delta)
		return 0
	var shots: int = 0
	var interval: float = 60.0 / _coax["rpm"]
	var remaining: float = delta
	while remaining > 0.0 and not is_zero_approx(remaining):
		if is_zero_approx(coax_remaining):
			coax_remaining = 0.0
		if coax_remaining >= remaining or is_equal_approx(coax_remaining, remaining):
			coax_remaining = maxf(0.0, coax_remaining - remaining)
			break
		remaining -= coax_remaining
		coax_remaining = interval
		shots += 1
	return shots


func step_dispersion(speed_mps: float, hull_turn_dps: float, turret_turn_dps: float, delta: float) -> void:
	var target: float = _fire_control["stationary_cone_deg"]
	if absf(speed_mps) > _fire_control["moving_speed_threshold_mps"] or absf(hull_turn_dps) > _fire_control["turning_threshold_dps"]:
		target = _fire_control["moving_cone_deg"]
	elif absf(turret_turn_dps) > _fire_control["turning_threshold_dps"]:
		target = _fire_control["turret_turning_cone_deg"]
	var rate: float = _fire_control["grow_dps"] if target > dispersion_deg else _fire_control["shrink_dps"]
	dispersion_deg = move_toward(dispersion_deg, target, rate * maxf(0.0, delta))


## Uniform disk in a cone, driven only by the injected CORE weapons stream.
static func spread_direction(muzzle_basis: Basis, cone_deg: float, rng: RandomNumberGenerator) -> Vector3:
	var radius: float = sqrt(rng.randf()) * tan(deg_to_rad(cone_deg))
	var angle: float = rng.randf() * TAU
	return (-muzzle_basis.z + muzzle_basis.x * (radius * cos(angle)) + muzzle_basis.y * (radius * sin(angle))).normalized()


func _reload_span() -> float:
	return maxf(_main["minimum_reload_s"], _main["reload_s"])
