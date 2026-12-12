## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
## One probe and its accumulated impulses for the current physics step.
class_name JoltVehicleWheel
extends RefCounted

var track: JoltVehicleTrack
var rest: Vector3
var offset: Vector3  # World axes, relative to body origin (Godot apply_impulse).
var arm: Vector3     # World axes, relative to the center of mass.
var normal: Vector3
var forward: Vector3
var lateral: Vector3
var normal_impulse: float
var longitudinal_limit: float
var lateral_limit: float
var longitudinal_impulse: float
var lateral_impulse: float
var longitudinal_mass: float
var lateral_mass: float


func _init(wheel_rest: Vector3, belt: JoltVehicleTrack) -> void:
	rest = wheel_rest
	track = belt


func impulse() -> Vector3:
	return normal * normal_impulse + forward * longitudinal_impulse + lateral * lateral_impulse


func set_contact(point: Vector3, center: Vector3, up: Vector3, right: Vector3) -> void:
	offset = point
	arm = point - center
	normal = up
	forward = normal.cross(right).normalized()
	lateral = forward.cross(normal).normalized()


## VehicleConstraint frequency/damping, using one share of the sprung mass.
## Preload balances gravity at the authored rest. Never pull on the ground.
func spring_load(config: Dictionary, compression: float, opposite: float, normal_speed: float,
		alignment: float, gravity: float, sprung_mass: float) -> float:
	var omega: float = TAU * config["frequency_hz"]
	var damping: float = 2.0 * config["damping_ratio"] * omega
	if normal_speed > 0.0:
		damping *= config["rebound_damping_scale"]
	var travel: float = compression + (compression - opposite) * config["anti_roll_strength"]
	var acceleration: float = (gravity + omega * omega * travel - damping * normal_speed) / alignment
	return sprung_mass * clampf(acceleration, 0.0, gravity * config["maximum_spring_load"])


## WheelTV has constant friction in Jolt. Use WheelWV slip curves here,
## including a nonzero static coefficient at zero slip for parking on hills.
func prepare_friction(config: Dictionary, velocity: Vector3, pivot: bool, inv_mass: float,
		inv_inertia: Basis, belt_inv_mass: float) -> void:
	var speed: float = velocity.dot(forward)
	var side_speed: float = velocity.dot(lateral)
	var denominator: float = maxf(absf(speed), config["slip_speed_floor_mps"])
	var slip: float = absf(track.surface_speed() - speed) / denominator
	var angle: float = rad_to_deg(atan2(absf(side_speed), denominator))
	longitudinal_limit = normal_impulse * JoltVehicleEngine.sample_curve(config["longitudinal"], slip)
	lateral_limit = normal_impulse * JoltVehicleEngine.sample_curve(config["lateral_deg"], angle)
	if pivot:
		lateral_limit *= config["pivot_lateral_scale"]
	if track.brake_impulse > 0.0:
		longitudinal_limit = minf(longitudinal_limit, track.brake_impulse)
		belt_inv_mass = 0.0
	var axis: Vector3 = arm.cross(forward)
	longitudinal_mass = 1.0 / (inv_mass + axis.dot(inv_inertia * axis) + belt_inv_mass)
	axis = arm.cross(lateral)
	lateral_mass = 1.0 / (inv_mass + axis.dot(inv_inertia * axis))
	longitudinal_impulse = 0.0
	lateral_impulse = 0.0
