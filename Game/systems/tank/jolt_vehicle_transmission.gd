## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
class_name JoltVehicleTransmission
extends RefCounted

var gear: int = 0
var clutch: float = 1.0
var _switch_left: float = 0.0
var _release_left: float = 0.0
var _latency_left: float = 0.0
var _settings: Dictionary


func _init(settings: Dictionary) -> void:
	configure(settings)


func configure(settings: Dictionary) -> void:
	_settings = settings
	gear = clampi(gear, -settings["reverse_gear_ratios"].size(), settings["gear_ratios"].size())
	_release_left = minf(_release_left, settings["clutch_release_time_s"])


func ratio() -> float:
	if gear == 0:
		return 0.0
	var gears: Array = _settings["gear_ratios"] if gear > 0 else _settings["reverse_gear_ratios"]
	return gears[absi(gear) - 1]


func update(delta: float, rpm: float, forward: float, can_shift_up: bool) -> void:
	var previous: int = gear
	if gear == 0 or forward * gear < 0.0:
		gear = int(signf(forward))
	elif _latency_left <= 0.0:
		if can_shift_up and rpm > _settings["shift_up_rpm"]:
			var gears: Array = _settings["gear_ratios"] if gear > 0 else _settings["reverse_gear_ratios"]
			if absi(gear) < gears.size():
				gear += signi(gear)
		elif rpm < _settings["shift_down_rpm"] and (absi(gear) > 1 or forward == 0.0):
			gear -= signi(gear)

	if previous != gear:
		_switch_left = _settings["switch_time_s"] if previous != 0 else 0.0
		_release_left = _settings["clutch_release_time_s"]
		_latency_left = _settings["switch_latency_s"]
		clutch = 0.0
	# Carry fractional time across phases so short shifts do not cost extra ticks.
	var switching: float = minf(delta, _switch_left)
	_switch_left -= switching
	delta -= switching
	if _switch_left > 0.0:
		return
	var releasing: float = minf(delta, _release_left)
	_release_left -= releasing
	if _release_left > 0.0:
		clutch = 1.0 - _release_left / _settings["clutch_release_time_s"]
	else:
		clutch = 1.0
		_latency_left = maxf(0.0, _latency_left - (delta - releasing))


## TrackedVehicleController couples RPM directly. Approximate finite clutch
## strength by limiting transferable torque to the slip available up to redline.
func output_torque(engine_torque: float, available_slip_rad_s: float) -> float:
	var capacity: float = _settings["clutch_strength"] * maxf(0.0, available_slip_rad_s)
	return ratio() * clutch * minf(engine_torque, capacity)
