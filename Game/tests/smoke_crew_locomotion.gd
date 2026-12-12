## godot --headless --path Game --fixed-fps 60 --script res://tests/smoke_crew_locomotion.gd
extends SceneTree

const Gait = CrewLocomotionModel.Gait

var _checks := TestCase.new()
var _events: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _run() -> void:
	change_scene_to_file("res://scenes/test/crew_locomotion_test.tscn")
	await process_frame
	await _ticks(5)
	var actor: CharacterBody3D = current_scene.get_node("Officer")
	var tree: AnimationTree = actor.get_node("AnimationTree")
	var skeleton: Skeleton3D = tree.skeleton
	var spring: SpringBoneSimulator3D = skeleton.get_node("Ponytail")
	var model: CrewLocomotionModel = actor.model
	var events: Node = root.get_node("Events")
	var engine: EffectEngine = root.get_node("Effects").engine
	var config: Dictionary = root.get_node("DataDB").get_record(actor.locomotion_id)
	events.event_emitted.connect(func(type: StringName, payload: Dictionary) -> void:
		if payload.get("crew_id") == actor.crew_id:
			_events.append(type))
	_checks.assert_true(actor.is_on_floor() and tree.active, "ground and tree")
	_checks.assert_eq(spring.get_child_count(), 4)
	_checks.assert_eq(spring.get_joint_count(0), 3)
	for i: int in 3:
		var joint: Dictionary = config.ponytail.joints[i]
		_checks.assert_true(is_equal_approx(spring.get_joint_stiffness(0, i), joint.stiffness))
		_checks.assert_true(is_equal_approx(spring.get_joint_radius(0, i), joint.radius_m))

	# 실제 시험 씬의 분대 명령과 WASD 경로를 먼저 거친다.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = root.get_visible_rect().size * Vector2(0.5, 0.3)
	click.pressed = true
	Input.parse_input_event(click)
	await _ticks(4)
	_checks.assert_true(current_scene.get_node("Target").visible and actor.position.z < 0, "squad click")
	click.pressed = false
	Input.parse_input_event(click)
	Input.action_press("tank_forward")
	await _ticks(40)
	_checks.assert_true(not current_scene.get_node("Target").visible and model.gait == Gait.RUN, "keyboard override")
	_checks.assert_true(is_equal_approx(tree.get("parameters/Stride/scale"), model.playback_speed))
	_checks.assert_true(absf(model.ground_speed - config.run.max_speed_mps) < 0.01)
	Input.action_release("tank_forward")
	current_scene.set_physics_process(false)

	# 가속·회전 관성, 애니메이션 진행과 효과 변경 신호.
	actor.set_intent(Vector3.FORWARD, Gait.SPRINT)
	await _ticks(10)
	_checks.assert_true(spring.external_force.length() > 0.0, "inertia")
	await _ticks(30)
	var time: float = tree.get("parameters/Gait/sprint/current_position")
	await _ticks(4)
	_checks.assert_ne(tree.get("parameters/Gait/sprint/current_position"), time, "stride advances")
	_checks.assert_true(engine.add_source(actor.crew_id, "test_load", "item",
		[{"id": "load", "kind": "modifier", "key": "move", "value": -20}]).is_empty())
	await _ticks(15)
	_checks.assert_true(absf(model.ground_speed - config.sprint.max_speed_mps * 0.8) < 0.01, "effect signal")
	engine.remove_source(actor.crew_id, "test_load")
	await _ticks(15)
	actor.set_intent(Vector3.BACK, Gait.SPRINT)
	await _ticks(49)
	_checks.assert_true(model.phase == CrewLocomotionModel.Phase.PIVOT and model.speed == 0.0)
	var lean: CrewLean = skeleton.find_children("*", "CrewLean", false, false).front()
	_checks.assert_true(lean.planted_foot >= 0, "modifier ran")
	var contacts: Array[Vector3] = []
	var sample_foot := func() -> void:
		if lean.planted_foot >= 0:
			contacts.append(skeleton.to_global(skeleton.get_bone_global_pose(lean.planted_foot).origin))
	skeleton.skeleton_updated.connect(sample_foot)
	await _ticks(10)
	skeleton.skeleton_updated.disconnect(sample_foot)
	_checks.assert_true(contacts.size() >= 2, "plant samples")
	for point: Vector3 in contacts:
		_checks.assert_true((point - contacts[0]).slide(Vector3.UP).length() < 0.001, "plant drift")
	await _ticks(45)
	_checks.assert_true(model.velocity.z > 0.0, "reverse")
	actor.set_intent(Vector3.ZERO, Gait.IDLE)
	await _ticks(50)
	for type: StringName in [&"gait_changed", &"sprint_started", &"sprint_stopped", &"sharp_turn", &"pivot", &"stopped"]:
		_checks.assert_true(type in _events, str(type))

	# 6 m 경사로 → 발판 → 20 cm 단차. 커다란 낙차에 도달하기 전에 검사한다.
	actor.global_position = Vector3(4, 0, 0.5)
	actor.set_intent(Vector3.FORWARD, Gait.RUN)
	var uphill: bool = false
	var stepped: bool = false
	for i: int in 300:
		await physics_frame
		if actor.position.z < -2 and actor.position.z > -5:
			uphill = actor.position.y > 0.2 and model.ground_speed < config.run.max_speed_mps
		if actor.position.z < -10.6:
			stepped = actor.is_on_floor() and absf(actor.position.y - 1) < 0.02
			break
	_checks.assert_true(uphill and stepped, "ramp and step-down %s" % actor.position)
	actor.global_position = Vector3(-5, 0, 0)
	await _ticks(85)
	_checks.assert_true(actor.is_on_wall() and model.ground_speed < 0.01 and model.weights.x > 0.99, "blocked stride")
	actor.set_intent(Vector3.BACK, Gait.RUN)
	await _ticks(2)
	_checks.assert_true(model.phase == CrewLocomotionModel.Phase.PIVOT, "no stored momentum against wall")
	for failure: String in _checks.failures:
		printerr(failure)
	print("CREW-006 smoke: %d failures" % _checks.failures.size())
	quit(0 if _checks.failures.is_empty() else 1)
