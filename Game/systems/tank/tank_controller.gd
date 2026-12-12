## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
## TANK-009: Godot adapter. Hull-local -Z is forward.
class_name TankController
extends RigidBody3D

signal motion_sampled(forward_speed_mps: float, yaw_rate_rps: float, delta: float)
signal tracks_sampled(left_mps: float, right_mps: float, delta: float)

@export var tank_id: String = "tank_tiger_test"

var _model: JoltTrackedVehicleModel
var _probe: PhysicsRayQueryParameters3D
var _probe_height: float

@onready var _collision: CollisionShape3D = $HullCollision
@onready var _suspension: Node = $Suspension
@onready var _muzzle: Node3D = $Model/Tiger/TurretPivot/GunPivot/Gun_Recoil/Muzzle


func _ready() -> void:
	_probe = PhysicsRayQueryParameters3D.new()
	_probe.exclude = [get_rid()]
	DataDB.data_reloaded.connect(_reload_config)
	_reload_config()


func _reload_config() -> void:
	var record: Dictionary = DataDB.get_record(tank_id)
	if record.is_empty():
		push_error("TankController: missing tank data " + tank_id)
		return
	var hull: Dictionary = record["hull"]
	var count: int = int(record["suspension"]["wheels_per_side"])
	if _model == null or _model.wheels.size() != count * 2:
		var rests: PackedVector3Array = _suspension.bind_wheels(count)
		if rests.is_empty():
			return
		_model = JoltTrackedVehicleModel.new(record, rests)
	else:
		_model.configure(record)
	_probe_height = record["suspension"]["maximum_compression_m"]
	var dimensions: Array = hull["collision_size_m"]
	var center: Array = hull["collision_center_m"]
	var box := BoxShape3D.new()
	box.size = Vector3(dimensions[0], dimensions[1], dimensions[2])
	_collision.shape = box
	_collision.position = Vector3(center[0], center[1], center[2])
	mass = record["mass_kg"]
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = _model.center_of_mass


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _model == null:
		return
	var delta: float = state.step
	var pose: Transform3D = state.transform
	var up: Vector3 = pose.basis.y
	var velocity: Vector3 = state.linear_velocity
	var spin: Vector3 = state.angular_velocity
	var space: PhysicsDirectSpaceState3D = state.get_space_state()
	var reach: Vector3 = up * _model.suspension.ray_length()
	_probe.collision_mask = collision_mask
	_model.begin_step(delta)
	for i: int in _model.wheels.size():
		_probe.from = pose * _model.wheels[i].rest + up * _probe_height
		_probe.to = _probe.from - reach
		var hit: Dictionary = space.intersect_ray(_probe)
		if hit.is_empty():
			_model.sample_wheel(i, pose.basis, -1.0, up)
		else:
			_model.sample_wheel(i, pose.basis, _probe.from.distance_to(hit["position"]), hit["normal"])
	_model.solve(InputRouter.tank_movement(), pose.basis, velocity, spin,
		state.inverse_inertia_tensor, state.total_gravity, delta)
	# custom_integrator keeps gravity and contact reactions in the same tick,
	# including the velocity sampled by the camera and fire control.
	state.apply_central_impulse(mass * state.total_gravity * delta)
	for wheel: JoltVehicleWheel in _model.contacts:
		state.apply_impulse(wheel.impulse(), wheel.offset)
	_suspension.apply_compressions(_model.suspension.compressions)
	motion_sampled.emit(velocity.dot(-pose.basis.z), spin.dot(up), delta)
	tracks_sampled.emit(_model.left.surface_speed(), _model.right.surface_speed(), delta)


func contact_count() -> int:
	return _model.contacts.size() if _model != null else 0


func wheel_compression(index: int) -> float:
	return _model.suspension.compressions[index]


## TANK-003 call signature. Contact friction and suspension now dissipate recoil.
func apply_recoil_velocity(pulse: Vector3, _decay_per_s: float) -> void:
	apply_impulse(mass * pulse, _muzzle.global_position - global_position)
