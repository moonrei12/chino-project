## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
class_name JoltVehicleTrack
extends RefCounted

var angular_velocity: float = 0.0
var ratio: float = 1.0
var inertia: float
var differential: float
var radius: float
var contacts: int = 0
var brake_impulse: float = 0.0
var _settings: Dictionary


func configure(settings: Dictionary, sprocket_radius: float) -> void:
	_settings = settings
	inertia = settings["inertia_kg_m2"]
	differential = settings["differential_ratio"]
	radius = sprocket_radius


func surface_speed() -> float:
	return angular_velocity * radius


func pre_collide(delta: float) -> void:
	angular_velocity *= maxf(0.0, 1.0 - _settings["angular_damping"] * delta)
	contacts = 0
	brake_impulse = 0.0


func drive(torque: float, delta: float) -> void:
	angular_velocity += torque * differential * ratio * delta / inertia


func brake(pedal: float, delta: float) -> void:
	var impulse: float = pedal * _settings["max_brake_torque_nm"] * delta
	var to_lock: float = absf(angular_velocity) * inertia
	angular_velocity = move_toward(angular_velocity, 0.0, impulse / inertia)
	if impulse > to_lock and contacts > 0:
		# Equal road wheels share the unused torque once the belt locks.
		brake_impulse = (impulse - to_lock) / (radius * contacts)
