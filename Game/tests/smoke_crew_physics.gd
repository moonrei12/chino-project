## godot --headless --path Game --fixed-fps 60 --script res://tests/smoke_crew_physics.gd
extends SceneTree

const Gait = CrewLocomotionModel.Gait
const State = CrewImpactModel.State

var _checks := TestCase.new()
var _actor: CharacterBody3D
var _model: CrewLocomotionModel
var _events: Node
var _config: Dictionary
var _impacts: Array[StringName] = []


class Mover:
	extends CharacterBody3D
	var mass_kg: float

	func _physics_process(_delta: float) -> void:
		move_and_slide()


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await _ticks(2)
	key.pressed = false
	Input.parse_input_event(key)


func _fresh() -> void:
	change_scene_to_file("res://scenes/test/crew_locomotion_test.tscn")
	await scene_changed
	await _ticks(5)
	_actor = current_scene.get_node("Officer")
	_model = _actor.model
	_impacts.clear()


func _run() -> void:
	_events = root.get_node("Events")
	_events.event_emitted.connect(func(type: StringName, payload: Dictionary) -> void:
		if type in [&"crew_stumbled", &"crew_knocked_down"]:
			_impacts.append(type)
			_checks.assert_eq(payload.crew_id, _actor.crew_id)
			_checks.assert_true(payload.speed_mps > 0.0 and payload.normal.is_normalized()))
	await _fresh()
	_config = root.get_node("DataDB").get_record(_actor.locomotion_id)
	await _forces_and_conditions()
	await _wall(Gait.RUN, State.STUMBLE, &"crew_stumbled")
	await _wall(Gait.SPRINT, State.KNOCKDOWN, &"crew_knocked_down")
	await _bump(false)
	await _bump(true)
	await _character()
	await _tank()
	await _ram()
	await _ragdoll()
	for failure: String in _checks.failures:
		printerr(failure)
	print("CREW-006 physics smoke: %d failures" % _checks.failures.size())
	quit(0 if _checks.failures.is_empty() else 1)


func _forces_and_conditions() -> void:
	Input.action_press("tank_forward")
	await _ticks(40)
	await _key(KEY_I)
	await _key(KEY_L)
	await _key(KEY_T)
	await _ticks(30)
	var conditions: Dictionary = _config.conditions
	var penalty: float = conditions.injured.move + conditions.loaded.move + conditions.rubble.move
	_checks.assert_true(is_equal_approx(_model.speed, _config.run.max_speed_mps * (1.0 + penalty / 100.0)), "live effects")
	await _key(KEY_F)
	_checks.assert_true(_model.impact.velocity.x > 0.0 and _model.velocity.z < 0.0, "shove while running")
	_checks.assert_true(_model.impact.control < 0.1, "control dip")
	await _ticks(35)
	_checks.assert_true(is_equal_approx(_model.impact.control, 1.0) and _model.impact.velocity.is_zero_approx())
	Input.action_release("tank_forward")
	await _ticks(20)
	_events.emit_event(&"explosion", {"position": Vector3.UP * 100, "radius_m": 1, "impulse": 100})
	_checks.assert_eq(_model.impact.velocity, Vector3.ZERO, "outside blast")
	_events.emit_event(&"explosion", {"position": _actor.global_position, "radius_m": 3, "impulse": 280})
	await _ticks(10)
	_checks.assert_true(not _actor.is_on_floor() and _actor.velocity.y > 0.0, "center launch")
	await _ticks(50)
	_checks.assert_true(_actor.is_on_floor() and _actor.position.y < 0.01, "center landing")
	var actions: GridContainer = current_scene.get_node("Overlay/Panel/Rows/Actions")
	actions.get_child(0).pressed.emit()
	var demo: Dictionary = _config.demo
	var kick: float = demo.blast_impulse_ns * (1.0 - demo.blast_distance_m / demo.blast_radius_m)
	_checks.assert_true(is_equal_approx(_model.impact.velocity.x, kick / _config.impact.mass_kg), "blast button and mass")
	_checks.assert_eq(_model.impact.source, &"explosion")
	await _ticks(4)
	_checks.assert_true(_actor.position.x > 0.8 and _model.ground_speed < 0.01, "sliding without cycling feet")


func _wall(gait: Gait, state: State, event: StringName) -> void:
	await _fresh()
	current_scene.set_physics_process(false)
	_actor.position = Vector3(-5, 0, 0)
	_actor.set_intent(Vector3.FORWARD, gait)
	var reacted: bool = false
	for i: int in 115:
		await physics_frame
		if _model.impact.state == state and _model.impact.tilt.x > 0.0 and _model.impact.control == 0.0:
			reacted = true
	_checks.assert_true(reacted, "wall reaction " + event)
	_checks.assert_eq(_impacts, [event], "one event per impact")


func _bump(mover_first: bool) -> void:
	await _fresh()
	var mover: CharacterBody3D = load("res://scenes/crew/female_officer.tscn").instantiate()
	mover.position = Vector3(0, 0, 3)
	mover.crew_id = "crew_bump"
	current_scene.add_child(mover)
	if mover_first:
		current_scene.move_child(mover, 0)
	mover.set_intent(Vector3.FORWARD, Gait.RUN)
	var separation: float = INF
	for i: int in 80:
		await physics_frame
		separation = minf(separation, mover.position.distance_to(_actor.position))
	_checks.assert_eq(_model.impact.source, &"crew", "mover first %s" % mover_first)
	_checks.assert_true(_actor.position.z < -0.01 and _actor.position.z > -0.5, "soft bump")
	_checks.assert_true(separation >= 2.0 * _actor.get_node("Collision").shape.radius - 0.002, "no overlap")
	_checks.assert_true(_impacts.is_empty(), "teammate isn't a wall")


func _character() -> void:
	await _fresh()
	var mover := Mover.new()
	mover.mass_kg = _config.impact.mass_kg * 3.0
	mover.position = Vector3(0, 0, 2)
	mover.velocity = Vector3.FORWARD * 4.0
	mover.add_child(_actor.get_node("Collision").duplicate())
	current_scene.add_child(mover)
	for i: int in 35:
		await physics_frame
		if _model.impact.source == &"character":
			break
	var expected: float = 3.0 - _config.impact.friction_mps2 / Engine.physics_ticks_per_second
	_checks.assert_eq(_model.impact.source, &"character")
	_checks.assert_true(absf(-_model.impact.velocity.z - expected) < 0.01, "character mass ratio")


func _tank() -> void:
	await _fresh()
	_actor.position = Vector3(0, 0, -8)
	await _ticks(5)
	var tank: CharacterBody3D = load("res://scenes/tank/tiger_tank.tscn").instantiate()
	current_scene.add_child(tank)
	root.get_node("InputRouter").set_mode(InputMode.Mode.TANK)
	Input.action_press("tank_forward")
	await _ticks(160)
	Input.action_release("tank_forward")
	_checks.assert_eq(_model.impact.source, &"tank")
	_checks.assert_true(_actor.position.z < -8.2, "tank moves idle crew")


func _ram() -> void:
	await _fresh()
	Input.action_press("tank_forward")
	await _ticks(40)
	await _key(KEY_V)
	await _ticks(13)
	Input.action_release("tank_forward")
	var box: RigidBody3D = current_scene.get_node("Ram")
	_checks.assert_eq(_model.impact.source, &"rigid_body")
	_checks.assert_true(_model.impact.velocity.x > 1.0 and box.linear_velocity.x < _config.demo.box_speed_mps, "ram")
	_checks.assert_true(absf(_model.ground_speed - _config.run.max_speed_mps) < 0.02, "lateral drift excluded from stride")


func _ragdoll() -> void:
	await _fresh()
	await _key(KEY_C)
	_checks.assert_true(current_scene.get_node("CloseUp").current, "inspect toggle")
	Input.action_press("tank_forward")
	await _ticks(45)
	var rig: PhysicalBoneSimulator3D = _actor.animation.ragdoll
	var hips: PhysicalBone3D = rig.get_node("Hips")
	var chest: PhysicalBone3D = rig.get_node("UpperChest")
	_checks.assert_eq(rig.get_child_count(), 17)
	for part: PhysicalBone3D in rig.get_children():
		_checks.assert_true(part.get_bone_id() >= 0 and part.get_child(0).shape is CapsuleShape3D, part.name)
	_events.emit_event(&"crew_hit", {"crew_id": "crew_other", "impulse": Vector3.RIGHT})
	_checks.assert_true(not rig.is_simulating_physics(), "ignore unrelated hits")
	await _key(KEY_H)
	_checks.assert_true(chest.is_simulating_physics() and not hips.is_simulating_physics(), "partial hit")
	var start: float = rig.influence
	var origin: Vector3 = _actor.position
	await _ticks(12)
	_checks.assert_true(rig.influence < start and rig.influence > 0.0 and _actor.position.z < origin.z, "blend during run")
	_checks.assert_true(chest.global_position.distance_to(hips.global_position) < 0.6, "attached to moving torso")
	await _ticks(16)
	_checks.assert_true(not rig.is_simulating_physics() and rig.influence == 0.0 and _actor.animation.active, "back to animation")
	_events.emit_event(&"crew_hit", {"crew_id": _actor.crew_id, "impulse": Vector3.RIGHT * 5, "bone": &"LeftUpperArm"})
	await _ticks(3)
	_checks.assert_true(rig.get_node("LeftUpperArm").is_simulating_physics() and not chest.is_simulating_physics(), "hit bone")
	var motion: Vector3 = _actor.velocity
	_events.emit_event(&"crew_died", {"crew_id": _actor.crew_id})
	Input.action_release("tank_forward")
	_checks.assert_true(_actor.is_dead and not _actor.is_physics_processing() and not _actor.animation.active)
	_checks.assert_true(rig.influence == 1.0 and motion.z < 0.0)
	for part: PhysicalBone3D in rig.get_children():
		_checks.assert_true(part.is_simulating_physics() and part.linear_velocity.is_equal_approx(motion), "inherits " + part.name)
	origin = _actor.position
	await _ticks(100)
	_checks.assert_true(_actor.get_node("Collision").disabled and _actor.position == origin, "capsule off")
	_checks.assert_true(hips.global_position.y > 0 and hips.global_position.y < 0.35 and hips.global_position.z < origin.z, "settles on floor")
	await _key(KEY_R)
	await _ticks(4)
	_checks.assert_true(not current_scene.get_node("Officer").is_dead, "reset")
	await _key(KEY_K)
	_checks.assert_true(current_scene.get_node("Officer").is_dead, "death key")
