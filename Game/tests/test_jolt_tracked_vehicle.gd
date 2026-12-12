extends TestCase

const DRIVE := Vector2(0, 1)
const REVERSE := Vector2(0, -1)


## Integrate the very same impulses as TankController on an infinite plane.
## Box inertia about the low COM. No node, collision server or hidden velocity clamp.
class Rig:
	var model: JoltTrackedVehicleModel
	var record: Dictionary
	var position: Vector3
	var basis: Basis
	var velocity: Vector3
	var spin: Vector3
	var normal: Vector3
	var delta: float
	var local_inverse: Basis
	var gravity: Vector3 = Vector3.DOWN * 9.8
	var peak_speed: float
	var max_offset: float

	func _init(tank: Dictionary, hz: int = 60, plane: Basis = Basis.IDENTITY) -> void:
		record = tank
		delta = 1.0 / hz
		basis = plane
		normal = plane.y
		var size: Array = record["hull"]["collision_size_m"]
		var mass: float = record["mass_kg"]
		var height: float = record["hull"]["collision_center_m"][1] - record["jolt_drive"]["center_of_mass_y_m"]
		local_inverse = Basis.from_scale(Vector3(
			1.0 / (mass * ((size[1] ** 2 + size[2] ** 2) / 12.0 + height ** 2)),
			12.0 / (mass * (size[0] ** 2 + size[2] ** 2)),
			1.0 / (mass * ((size[0] ** 2 + size[1] ** 2) / 12.0 + height ** 2))))
		var rests := PackedVector3Array()
		var count: int = int(record["suspension"]["wheels_per_side"])
		var radius: float = record["suspension"]["wheel_radius_m"] + record["suspension"]["tread_contact_padding_m"]
		for side: int in [-1, 1]:
			for station: int in count:
				var z: float = (station - (count - 1) * 0.5) * 0.515
				rests.append(Vector3(side * record["running_gear"]["track_width_m"] * 0.5, radius, z))
		model = JoltTrackedVehicleModel.new(record, rests)

	func speed() -> float:
		return velocity.dot(-basis.z)

	func advance(input: Vector2, ticks: int) -> void:
		for tick: int in ticks:
			var inverse: Basis = basis * local_inverse * basis.transposed()
			var center: Vector3 = position + basis * model.center_of_mass
			model.begin_step(delta)
			for i: int in model.wheels.size():
				var origin: Vector3 = position + basis * model.wheels[i].rest + basis.y * record["suspension"]["maximum_compression_m"]
				var distance: float = origin.dot(normal) / basis.y.dot(normal)
				model.sample_wheel(i, basis, distance, normal)
			model.solve(input, basis, velocity, spin, inverse, gravity, delta)
			velocity += gravity * delta
			for wheel: JoltVehicleWheel in model.contacts:
				var impulse: Vector3 = wheel.impulse()
				velocity += impulse / record["mass_kg"]
				spin += inverse * wheel.arm.cross(impulse)
			if not spin.is_zero_approx():
				basis = (Basis(spin.normalized(), spin.length() * delta) * basis).orthonormalized()
			position = center + velocity * delta - basis * model.center_of_mass
			peak_speed = maxf(peak_speed, speed())
			max_offset = maxf(max_offset, position.length())


func _record() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tanks.json"))["tanks"][0]


func test_torque_linear_curve_throttle_and_free_engine() -> void:
	var config: Dictionary = _record()["jolt_drive"]["engine"]
	var motor := JoltVehicleEngine.new(config)
	assert_eq(motor.rpm, config["min_rpm"])
	motor.set_rpm(config["max_rpm"] * 0.33)
	assert_true(is_equal_approx(motor.torque(0.5), config["max_torque_nm"] * 0.45))
	motor.set_rpm(config["max_rpm"] * 0.83)
	assert_true(is_equal_approx(motor.torque(1.0), config["max_torque_nm"] * 0.9))
	var initial: float = motor.rpm
	motor.free_run(0.0, 0.1)
	assert_true(motor.rpm < initial)
	motor.free_run(1.0, 1.0)
	assert_eq(motor.rpm, config["max_rpm"])
	motor.set_rpm(-1.0)
	assert_eq(motor.rpm, config["min_rpm"])
	assert_eq(JoltVehicleEngine.sample_curve(config["torque_curve"], 2.0), 0.8)


func test_auto_gears_clutch_latency_and_direction_change() -> void:
	var config: Dictionary = _record()["jolt_drive"]["transmission"]
	var box := JoltVehicleTransmission.new(config)
	var ramp: float = config["clutch_release_time_s"]
	var high: float = config["shift_up_rpm"] + 1.0
	var low: float = config["shift_down_rpm"] - 1.0
	box.update(ramp * 0.5, low, 1.0, true)
	assert_eq(box.gear, 1)
	assert_true(is_equal_approx(box.clutch, 0.5))
	assert_true(is_equal_approx(box.output_torque(100.0, 1.0), box.ratio() * config["clutch_strength"] * 0.5))
	box.update(ramp * 0.5, high, 1.0, true)
	assert_eq(box.clutch, 1.0)
	box.update(config["switch_latency_s"], high, 1.0, true)
	assert_eq(box.gear, 1, "latency")
	box.update(0.01, high, 1.0, false)
	assert_eq(box.gear, 1, "airborne or pivot")
	box.update(0.01, high, 1.0, true)
	assert_eq(box.gear, 2)
	assert_eq(box.clutch, 0.0)
	box.update(1.0, high, 1.0, true)
	assert_eq(box.clutch, 1.0)
	box.update(1.0, low, 1.0, true)
	assert_eq(box.gear, 1)
	box.update(1.0, low, -1.0, true)
	assert_eq(box.ratio(), config["reverse_gear_ratios"][0])
	box.update(1.0, high, -1.0, true)
	assert_eq(box.gear, -2)
	box.update(1.0, low, -1.0, true)
	box.update(1.0, low, 0.0, true)
	assert_eq(box.gear, 0)


func test_drive_governor_brake_reverse_and_coast() -> void:
	var rig := Rig.new(_record())
	var hull: Dictionary = rig.record["hull"]
	rig.advance(DRIVE, 60)
	var launch: float = rig.speed()
	# 1 s launch tracks the data accel cap (governor-limited, not torque-limited).
	assert_true(launch > 0.8 * hull["accel_mps2"] and launch < 1.1 * hull["accel_mps2"], "launch %.2f" % launch)
	rig.advance(DRIVE, 660)
	var top: float = rig.speed()
	assert_true(absf(top - hull["max_speed_mps"]) < 0.03 and rig.peak_speed <= hull["max_speed_mps"] + 0.03)
	assert_eq(rig.model.transmission.gear, 4)
	rig.advance(Vector2.ZERO, 60)
	var coast: float = top - rig.speed()
	assert_true(absf(coast - hull["friction_decel_mps2"]) < 0.15)
	var before: float = rig.speed()
	rig.advance(REVERSE, 60)
	var braking: float = before - rig.speed()
	assert_true(absf(braking - hull["brake_mps2"]) < 0.25)
	assert_eq(rig.model.brake, 1.0)
	rig.advance(REVERSE, 240)
	assert_true(absf(rig.speed() + hull["reverse_speed_mps"]) < 0.03)
	print("Drive m/s: launch %.3f top %.3f reverse %.3f, m/s² coast %.3f brake %.3f" % [launch, top, rig.speed(), coast, braking])
	rig.advance(Vector2.ZERO, 240)
	var stopped: Vector3 = rig.position
	rig.advance(Vector2.ZERO, 300)
	assert_true(rig.velocity.length() < 0.001 and rig.position.distance_to(stopped) < 0.005)


func test_pivot_and_moving_steer() -> void:
	var rig := Rig.new(_record())
	rig.advance(Vector2.RIGHT, 120)
	assert_true(rig.model.left.surface_speed() > 0.0 and rig.model.right.surface_speed() < 0.0)
	assert_true(absf(rad_to_deg(rig.spin.y) + rig.record["hull"]["turn_rate_dps"]) < 2.0)
	assert_true(rig.max_offset < 0.04, "pivot translation %.5f" % rig.max_offset)
	rig = Rig.new(_record())
	rig.advance(DRIVE, 120)
	rig.advance(Vector2(1, 1), 60)
	assert_true(rig.model.left.surface_speed() > rig.model.right.surface_speed() and rig.model.right.surface_speed() > 0.0)
	assert_true(rig.spin.y < -0.1)
	assert_true(rig.basis.y.dot(Vector3.UP) > 0.9)


func test_parking_on_15_degree_grades() -> void:
	for axis: Vector3 in [Vector3.RIGHT, Vector3.FORWARD]:
		var rig := Rig.new(_record(), 60, Basis(axis, deg_to_rad(15.0)))
		rig.advance(Vector2.ZERO, 300)
		var drift: float = rig.position.slide(rig.normal).length()
		print("Grade 15° axis %s: drift %.6f m, speed %.6f m/s" % [axis, drift, rig.velocity.length()])
		assert_true(drift < 0.01 and rig.velocity.length() < 0.001)
		assert_eq(rig.model.contacts.size(), 16)


func test_fixed_tick_consistency() -> void:
	var speeds: Array[float] = []
	var distances: Array[float] = []
	for hz: int in [30, 60, 144]:
		var rig := Rig.new(_record(), hz)
		rig.advance(DRIVE, 5 * hz)
		rig.advance(Vector2.ZERO, hz)
		speeds.append(rig.speed())
		distances.append(-rig.position.z)
		assert_true(rig.basis.y.dot(Vector3.UP) > 0.99)
		var pivot := Rig.new(_record(), hz)
		pivot.advance(Vector2.LEFT, 2 * hz)
		assert_true(absf(rad_to_deg(pivot.spin.y) - pivot.record["hull"]["turn_rate_dps"]) < 1.0)
		assert_true(pivot.max_offset < 0.01, "left pivot at %d Hz" % hz)
	print("30/60/144 Hz after 5 s drive + 1 s coast: m/s %s, m %s" % [speeds, distances])
	# Discrete shift thresholds and semi-implicit integration, < 3% at 6 s.
	assert_true(speeds.max() - speeds.min() < 0.15)
	# Relative so faster accel data does not tighten the tolerance (was 0.5 m at ~33 m).
	assert_true(distances.max() - distances.min() < 0.015 * distances.max())


func test_contact_limits_and_airborne_drive() -> void:
	var rig := Rig.new(_record())
	rig.advance(DRIVE, 30)
	for wheel: JoltVehicleWheel in rig.model.contacts:
		assert_true(wheel.normal_impulse > 0.0)
		assert_true(absf(wheel.longitudinal_impulse) <= wheel.longitudinal_limit)
		assert_true(absf(wheel.lateral_impulse) <= wheel.lateral_limit)
	rig.position.y += 2.0
	var before: float = rig.velocity.z
	rig.advance(DRIVE, 10)
	assert_eq(rig.model.contacts.size(), 0)
	assert_eq(rig.velocity.z, before, "no propulsion in air")
	assert_true(rig.velocity.y < 0.0)


func test_spring_preload_damping_and_slip_limits() -> void:
	var rig := Rig.new(_record())
	var wheel: JoltVehicleWheel = rig.model.wheels[0]
	var spring: Dictionary = rig.record["suspension"]
	var load_per_wheel: float = rig.record["mass_kg"] * rig.gravity.length() / rig.model.wheels.size()
	var mass: float = rig.record["mass_kg"] / rig.model.wheels.size()
	assert_true(is_equal_approx(wheel.spring_load(spring, 0, 0, 0, 1, rig.gravity.length(), mass), load_per_wheel))
	assert_eq(wheel.spring_load(spring, 0, 0, 10, 1, rig.gravity.length(), mass), 0.0, "no tensile load")
	assert_true(is_equal_approx(wheel.spring_load(spring, 0, 0, -10, 1, rig.gravity.length(), mass),
		load_per_wheel * spring["maximum_spring_load"]))
	wheel.set_contact(Vector3.ZERO, rig.model.center_of_mass, Vector3.UP, Vector3.RIGHT)
	wheel.normal_impulse = load_per_wheel * rig.delta
	var friction: Dictionary = rig.record["jolt_drive"]["wheel_friction"]
	wheel.track.angular_velocity = 1.06 / wheel.track.radius
	wheel.prepare_friction(friction, Vector3(tan(deg_to_rad(3.0)), 0, -1), false, 1.0 / mass, rig.local_inverse, 0.0)
	assert_true(is_equal_approx(wheel.longitudinal_limit, wheel.normal_impulse * 1.2), "6 percent slip")
	assert_true(is_equal_approx(wheel.lateral_limit, wheel.normal_impulse * 0.9), "3 degrees sideslip")


func test_track_braking_consumes_rotation_before_lock() -> void:
	var rig := Rig.new(_record())
	var track: JoltVehicleTrack = rig.model.left
	track.contacts = 4
	var torque: float = rig.record["jolt_drive"]["tracks"]["max_brake_torque_nm"]
	track.angular_velocity = 1.5 * torque * rig.delta / track.inertia
	track.brake(1.0, rig.delta)
	assert_true(track.angular_velocity > 0.0)
	assert_eq(track.brake_impulse, 0.0)
	track.brake(1.0, rig.delta)
	assert_eq(track.angular_velocity, 0.0)
	assert_true(is_equal_approx(track.brake_impulse, 0.5 * torque * rig.delta / (track.contacts * track.radius)))
