## Ported from Jolt Physics (https://github.com/jrouwe/JoltPhysics), Copyright 2021 Jorrit Rouwe, MIT License
## Static-ground approximation of TrackedVehicleController and VehicleConstraint.
## All vectors are world-space. Only the adapter queries physics and applies impulses.
class_name JoltTrackedVehicleModel
extends RefCounted

var engine: JoltVehicleEngine
var transmission: JoltVehicleTransmission
var left := JoltVehicleTrack.new()
var right := JoltVehicleTrack.new()
var suspension: SuspensionModel
var wheels: Array[JoltVehicleWheel] = []
var contacts: Array[JoltVehicleWheel] = []
var forward: float
var brake: float
var center_of_mass: Vector3
var _mass: float
var _width: float
var _drive: Dictionary
var _hull: Dictionary
var _springs: Dictionary
var _friction: Dictionary
var _inverse_inertia: Basis
var _velocity: Vector3
var _spin: Vector3
var _shaft_inertia: float
var _pivot: bool


func _init(record: Dictionary, rests: PackedVector3Array) -> void:
	# Left then right, paired by station for the anti-roll correction.
	for i: int in rests.size():
		wheels.append(JoltVehicleWheel.new(rests[i], left if i < rests.size() / 2 else right))
	suspension = SuspensionModel.new(record["suspension"], rests)
	engine = JoltVehicleEngine.new(record["jolt_drive"]["engine"])
	transmission = JoltVehicleTransmission.new(record["jolt_drive"]["transmission"])
	configure(record)


func configure(record: Dictionary) -> void:
	_mass = record["mass_kg"]
	_hull = record["hull"]
	_drive = record["jolt_drive"]
	_friction = _drive["wheel_friction"]
	_springs = record["suspension"]
	center_of_mass = Vector3.UP * _drive["center_of_mass_y_m"]
	_width = record["running_gear"]["track_width_m"]
	engine.configure(_drive["engine"])
	transmission.configure(_drive["transmission"])
	suspension.configure(_springs)
	for track: JoltVehicleTrack in [left, right]:
		track.configure(_drive["tracks"], record["running_gear"]["sprocket_radius_m"])


## TankTest inputs. Brake before changing direction, even after a key release.
func set_movement(movement: Vector2, speed: float) -> void:
	forward = clampf(movement.y, -1.0, 1.0)
	var steer: float = clampf(movement.x, -1.0, 1.0)
	var slow: bool = absf(speed) < _drive["pivot_threshold_mps"]
	left.ratio = 1.0
	right.ratio = 1.0
	brake = 0.0
	if forward * speed < 0.0 and not slow:
		forward = 0.0
		brake = 1.0
		return
	if steer != 0.0:
		var inner: JoltVehicleTrack = right if steer > 0.0 else left
		if slow and forward == 0.0 and _hull["pivot_turn"]:
			inner.ratio = -1.0
			forward = absf(steer)
		else:
			# Increase inner speed at high road speed to respect Tiger yaw limits.
			var fraction: float = minf(1.0, absf(speed) / _hull["max_speed_mps"])
			var yaw: float = deg_to_rad(_hull["turn_rate_dps"]) * (1.0 - fraction * _hull["moving_turn_reduction"])
			var difference: float = yaw * _width
			var minimum: float = 1.0 - difference / (absf(speed) + difference * 0.5)
			inner.ratio = lerpf(1.0, maxf(_drive["inner_track_ratio"], minimum), absf(steer))
	if forward == 0.0:
		brake = 1.0 if slow else minf(1.0, _hull["friction_decel_mps2"] / _hull["brake_mps2"])


func begin_step(delta: float) -> void:
	contacts.clear()
	left.pre_collide(delta)
	right.pre_collide(delta)


## A negative distance means a miss. Probe origins never include animated travel.
func sample_wheel(index: int, basis: Basis, distance: float, normal: Vector3) -> void:
	if normal.dot(Vector3.UP) < cos(deg_to_rad(_springs["maximum_ground_angle_deg"])):
		distance = -1.0
	suspension.sample_wheel(index, distance, normal.dot(basis.y))
	if not suspension.grounded[index]:
		return
	var wheel: JoltVehicleWheel = wheels[index]
	var point: Vector3 = basis * wheel.rest + basis.y * (_springs["maximum_compression_m"] - distance)
	wheel.set_contact(point, basis * center_of_mass, normal, basis.x)
	wheel.track.contacts += 1
	contacts.append(wheel)


func solve(movement: Vector2, basis: Basis, velocity: Vector3, spin: Vector3,
		inverse_inertia: Basis, gravity: Vector3, delta: float) -> void:
	var speed: float = velocity.dot(-basis.z)
	set_movement(movement, speed)
	var drive_impulse: float = _post_collide(speed, delta)
	if contacts.is_empty():
		return
	_inverse_inertia = inverse_inertia
	# Predict the free velocity at the end of this tick. Gravity is applied
	# by the rigid body, never included in the returned contact impulses.
	_velocity = velocity + gravity * delta
	_spin = spin
	var count: int = int(_springs["wheels_per_side"])
	for i: int in wheels.size():
		if not suspension.grounded[i]:
			continue
		var wheel: JoltVehicleWheel = wheels[i]
		var opposite: int = (i + count) % wheels.size()
		var travel: float = suspension.compressions[i]
		var other: float = suspension.compressions[opposite] if suspension.grounded[opposite] else travel
		var point_speed: float = (velocity + spin.cross(wheel.arm)).dot(wheel.normal)
		wheel.normal_impulse = delta * wheel.spring_load(_springs, travel, other, point_speed,
			basis.y.dot(wheel.normal), gravity.length(), _mass / wheels.size())
		_apply(wheel, wheel.normal * wheel.normal_impulse)

	for wheel: JoltVehicleWheel in contacts:
		var lever: float = wheel.track.radius * wheel.track.ratio
		wheel.prepare_friction(_friction, _velocity + _spin.cross(wheel.arm), _pivot,
			1.0 / _mass, _inverse_inertia, lever * lever / _shaft_inertia)
	# A light belt coupled to a heavy hull otherwise hands most torque to the
	# first wheels visited. Seed both sides symmetrically before correcting slip.
	if drive_impulse != 0.0:
		for wheel: JoltVehicleWheel in contacts:
			var track: JoltVehicleTrack = wheel.track
			_set_longitudinal(wheel, drive_impulse * track.differential * track.ratio / (track.radius * track.contacts))
	# Local projected iterations only. No warm start, position solve or second
	# body coupling. Submit one summed impulse per contact to Jolt afterwards.
	for iteration: int in int(_friction["solver_iterations"]):
		_solve_friction()


func _post_collide(speed: float, delta: float) -> float:
	var ratio: float = transmission.ratio()
	var connected: bool = ratio != 0.0 and transmission.clutch > 0.0
	if connected:
		var fastest: float = maxf(left.angular_velocity * left.differential * ratio,
			right.angular_velocity * right.differential * ratio)
		engine.set_rpm(fastest * JoltVehicleEngine.RPM_PER_RAD_S)
	else:
		# Automatic switching cuts the throttle on the free-running engine.
		engine.free_run(0.0, delta)
	_pivot = left.ratio * right.ratio < 0.0
	transmission.update(delta, engine.rpm, forward, connected and not _pivot and not contacts.is_empty())
	var slip: float = (_drive["engine"]["max_rpm"] - engine.rpm) / JoltVehicleEngine.RPM_PER_RAD_S
	var torque: float = transmission.output_torque(engine.torque(absf(forward)), slip)
	# Limit drive torque, never overwrite chassis velocity (impacts and slopes
	# remain physical). The speed governor accounts for both belt inertias.
	var speed_limit: float = _hull["max_speed_mps"] if forward > 0.0 else _hull["reverse_speed_mps"]
	var current: float = speed * signf(forward)
	if _pivot:
		speed_limit = deg_to_rad(_hull["turn_rate_dps"]) * _width * 0.5 * forward
		current = absf(left.surface_speed() - right.surface_speed()) * 0.5
	var accel: float = clampf((speed_limit - current) / delta, 0.0, _hull["accel_mps2"])
	var effective_mass: float = _mass * 0.5 + left.inertia / (left.radius * left.radius)
	var torque_limit: float = effective_mass * accel * left.radius / left.differential
	torque = clampf(torque, -torque_limit, torque_limit)
	left.drive(torque, delta)
	right.drive(torque, delta)
	_sync_tracks()
	left.brake(brake, delta)
	right.brake(brake, delta)
	return torque * delta


## Project both track momenta onto the common shaft. With opposite ratios
## the same projection preserves counter-rotation, as in SyncLeftRightTracks.
func _sync_tracks() -> void:
	_shaft_inertia = left.inertia * left.ratio * left.ratio + right.inertia * right.ratio * right.ratio
	var momentum: float = left.angular_velocity * left.inertia * left.ratio + right.angular_velocity * right.inertia * right.ratio
	left.angular_velocity = left.ratio * momentum / _shaft_inertia
	right.angular_velocity = right.ratio * momentum / _shaft_inertia


func _apply(wheel: JoltVehicleWheel, impulse: Vector3) -> void:
	_velocity += impulse / _mass
	_spin += _inverse_inertia * wheel.arm.cross(impulse)


func _set_longitudinal(wheel: JoltVehicleWheel, requested: float) -> void:
	var previous: float = wheel.longitudinal_impulse
	wheel.longitudinal_impulse = clampf(requested, -wheel.longitudinal_limit, wheel.longitudinal_limit)
	var change: float = wheel.longitudinal_impulse - previous
	_apply(wheel, change * wheel.forward)
	if wheel.track.brake_impulse == 0.0:
		# Reaction at the sprocket, with SyncLeftRightTracks folded in.
		var reaction: float = change * wheel.track.radius * wheel.track.ratio / _shaft_inertia
		left.angular_velocity -= left.ratio * reaction
		right.angular_velocity -= right.ratio * reaction


func _solve_friction() -> void:
	for wheel: JoltVehicleWheel in contacts:
		var track: JoltVehicleTrack = wheel.track
		var speed: float = (_velocity + _spin.cross(wheel.arm)).dot(wheel.forward)
		# The Tiger's staggered road wheels belong to a single belt. Evaluate
		# rolling at its centerline during a pivot to avoid a steering bias.
		if _pivot:
			var side: float = -1.0 if track == left else 1.0
			speed += _spin.dot(wheel.normal) * (side * _width * 0.5 - wheel.arm.dot(wheel.lateral))
		var desired: float = (track.surface_speed() - speed) * wheel.longitudinal_mass
		_set_longitudinal(wheel, wheel.longitudinal_impulse + desired)
	for wheel: JoltVehicleWheel in contacts:
		var speed: float = (_velocity + _spin.cross(wheel.arm)).dot(wheel.lateral)
		if _pivot:
			# Allow the belt to scrub about the center, resisting translation.
			speed += _spin.dot(wheel.normal) * wheel.arm.dot(wheel.forward)
		var previous: float = wheel.lateral_impulse
		wheel.lateral_impulse = clampf(previous - speed * wheel.lateral_mass, -wheel.lateral_limit, wheel.lateral_limit)
		_apply(wheel, (wheel.lateral_impulse - previous) * wheel.lateral)
