## 실제 씬/오토로드 입력 경로 검증: --headless --path Game --script res://tests/smoke_input_camera.gd
extends SceneTree

var _checks := TestCase.new()


class TestWeapons:
	extends Node
	signal main_fired


func _initialize() -> void:
	_run.call_deferred()


func _key(code: Key, pressed: bool = true, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _click(button: MouseButton, position: Vector2, pressed: bool = true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.global_position = position
	event.pressed = pressed
	Input.parse_input_event(event)


func _run() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	var router: Node = root.get_node("InputRouter")
	var state: Node = root.get_node("GameState")
	var db: Node = root.get_node("DataDB")
	var camera: Camera3D = current_scene.get_node("Camera")
	var tiger: Node3D = current_scene.get_node("Tiger")
	var config: Dictionary = db.get_record("camera_topdown")
	_checks.assert_eq(camera.target, tiger)
	_checks.assert_true(is_equal_approx(camera.global_position.y - tiger.global_position.y, config["default_height_m"]))
	_checks.assert_true(is_equal_approx(camera.global_rotation_degrees.x, -config["pitch_deg"]))
	_checks.assert_eq(state.state(), GameStateMachine.State.RUN)
	# Compare pure projection against Camera3D's own rays, including off-center points.
	var size: Vector2 = root.get_visible_rect().size
	for fraction: Vector2 in [Vector2(0.5, 0.5), Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
		var screen: Vector2 = size * fraction
		var expected: Variant = GroundProjection.ray_to_ground(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
		var actual: Variant = GroundProjection.screen_to_ground(screen, size, camera.get_camera_transform(), camera.get_camera_projection())
		_checks.assert_true(actual is Vector3 and expected is Vector3 and actual.is_equal_approx(expected), "Camera3D projection")
	var actions: Array[StringName] = []
	var moves: Array[Vector3] = []
	var selections: Array[int] = []
	router.action_requested.connect(func(action: StringName) -> void: actions.append(action))
	router.squad_move_requested.connect(func(point: Vector3) -> void: moves.append(point))
	router.squad_selected.connect(func(slot: int) -> void: selections.append(slot))
	var center: Vector2 = size / 2.0
	_click(MOUSE_BUTTON_RIGHT, center)
	await process_frame
	_checks.assert_eq(actions, [&"fire_coax"])
	_checks.assert_true(router.is_action_pressed(&"fire_coax"))
	_click(MOUSE_BUTTON_RIGHT, center, false)
	_key(KEY_TAB)
	await process_frame
	_checks.assert_eq(router.mode(), InputMode.Mode.SQUAD)
	_key(KEY_TAB, true, true)
	_key(KEY_TAB, false)
	await process_frame
	_checks.assert_eq(router.mode(), InputMode.Mode.SQUAD, "ignore key repeat")
	_key(KEY_3)
	_key(KEY_3, false)
	_click(MOUSE_BUTTON_RIGHT, center)
	await process_frame
	_checks.assert_eq(actions, [&"fire_coax", &"squad_select_3", &"squad_move"])
	_checks.assert_eq(selections, [3])
	_checks.assert_eq(moves.size(), 1)
	_checks.assert_true(not router.is_action_pressed(&"fire_coax"))
	_click(MOUSE_BUTTON_RIGHT, center, false)
	var before: float = camera.global_position.y
	_click(MOUSE_BUTTON_WHEEL_UP, center)
	_click(MOUSE_BUTTON_WHEEL_UP, center, false)
	await process_frame
	_checks.assert_true(is_equal_approx(camera.global_position.y, before - config["zoom_step_m"]))
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE, false)
	await process_frame
	_checks.assert_true(paused)
	_checks.assert_eq(state.state(), GameStateMachine.State.PAUSED)
	before = camera.global_position.y
	_key(KEY_TAB)
	_key(KEY_TAB, false)
	_click(MOUSE_BUTTON_WHEEL_DOWN, center)
	_click(MOUSE_BUTTON_WHEEL_DOWN, center, false)
	_key(KEY_W)
	await process_frame
	_checks.assert_eq(router.mode(), InputMode.Mode.SQUAD)
	_checks.assert_eq(router.tank_movement(), Vector2.ZERO)
	_checks.assert_eq(camera.global_position.y, before)
	_key(KEY_W, false)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE, false)
	await process_frame
	_checks.assert_true(not paused)
	_checks.assert_eq(state.state(), GameStateMachine.State.RUN)
	state.end_run(&"abandoned")
	state.start_run(123)
	_checks.assert_eq(router.mode(), InputMode.Mode.TANK, "new run resets input mode")
	_key(KEY_W)
	await process_frame
	_checks.assert_eq(router.tank_movement(), Vector2(0, 1))
	_key(KEY_W, false)
	await _check_tank_motion(tiger, db)
	for failure: String in _checks.failures:
		printerr("FAIL runtime input/camera: " + failure)
	print("Runtime input/camera smoke: %d failures" % _checks.failures.size())
	quit(0 if _checks.failures.is_empty() else 1)


func _physics_ticks(count: int) -> void:
	for tick: int in count:
		await physics_frame
	await process_frame


func _check_tank_motion(tiger: Node3D, db: Node) -> void:
	_checks.assert_true(tiger is CharacterBody3D, "Tiger uses the Jolt character body")
	if not tiger is CharacterBody3D:
		return
	var body: CharacterBody3D = tiger
	var hull: Dictionary = db.get_record("tank_tiger_test")["hull"]
	var shape: CollisionShape3D = body.get_node("HullCollision")
	var dimensions: Array = hull["collision_size_m"]
	var center: Array = hull["collision_center_m"]
	_checks.assert_eq(shape.shape.size, Vector3(dimensions[0], dimensions[1], dimensions[2]))
	_checks.assert_eq(shape.position, Vector3(center[0], center[1], center[2]))
	_checks.assert_true(body.has_node("Model") and body.has_node("HeadlightL") and body.has_node("HeadlightR"))
	await _physics_ticks(30)
	await _check_suspension(body, db)
	var before: Vector3 = body.global_position
	var yaw_before: float = body.rotation.y
	_key(KEY_D)
	await _physics_ticks(30)
	_key(KEY_D, false)
	await _physics_ticks(30)
	_checks.assert_true(body.rotation.y < yaw_before, "D pivots right")
	_checks.assert_true(Vector2(body.position.x - before.x, body.position.z - before.z).length() < 0.01, "pivot has no translation")
	before = body.global_position
	var forward: Vector3 = -body.global_basis.z
	_key(KEY_W)
	await _physics_ticks(60)
	_checks.assert_true((body.global_position - before).dot(forward) > 0.5, "W moves in hull-local -Z after turning")
	_checks.assert_true(body.is_on_floor(), "hull rests on the ground")
	_checks.assert_true(body.get_node("Model").rotation.x > 0.001, "W acceleration raises visual nose")
	_checks.assert_true(is_zero_approx(body.rotation.x) and is_zero_approx(body.rotation.z), "suspension never tilts CharacterBody")
	_checks.assert_eq(shape.rotation, Vector3.ZERO, "suspension never tilts collision")
	var old_box: Shape3D = shape.shape
	var speed_before: float = body.velocity.dot(forward)
	_checks.assert_true(db.reload(), "successful DataDB reload")
	_checks.assert_true(shape.shape != old_box, "data_reloaded rebuilds collision from data")
	await _physics_ticks(1)
	_checks.assert_true(body.velocity.dot(forward) >= speed_before, "reload preserves movement")
	_key(KEY_W, false)
	_key(KEY_S)
	await _physics_ticks(60)
	_checks.assert_true(body.velocity.dot(forward) < 0.0, "S brakes and reverses")
	_key(KEY_S, false)
	await _physics_ticks(180)
	_checks.assert_true(body.velocity.length() < 0.01, "friction brings hull to rest")
	# A temporary wall exercises real Jolt collision and feedback to the model.
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 5, 1)
	wall_collision.shape = wall_box
	wall.add_child(wall_collision)
	current_scene.add_child(wall)
	wall.global_basis = body.global_basis
	wall.global_position = body.global_position + forward * (dimensions[2] / 2.0 + 2.0) + Vector3.UP * 2.0
	before = body.global_position
	_key(KEY_W)
	await _physics_ticks(180)
	_key(KEY_W, false)
	_checks.assert_true((body.global_position - before).dot(forward) < 2.0, "hull cannot pass through wall")
	_checks.assert_true(body.velocity.length() < 0.01, "blocked hull loses drive speed")
	_key(KEY_S)
	await _physics_ticks(30)
	_key(KEY_S, false)
	_checks.assert_true(body.velocity.dot(forward) < 0.0, "reverse releases from wall without stored acceleration")
	wall.queue_free()


func _check_suspension(body: CharacterBody3D, db: Node) -> void:
	var visual: Node3D = body.get_node("Model")
	var suspension: Node = body.get_node("Suspension")
	var config: Dictionary = db.get_record("tank_tiger_test")["suspension"]
	_checks.assert_true(suspension.is_physics_processing(), "suspension initialized all 16 wheels")
	var wheel := visual.get_node_or_null("Tiger/Hull2/Wheel_L_01") as Node3D
	if wheel == null:
		_checks.assert_true(false, "expected wheel path exists")
		return
	var start_y: float = wheel.position.y
	# Keep the collision frame stationary while one wheel probes a small raised pad.
	body.set_physics_process(false)
	var pad := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.25, 0.08, 0.25)
	collision.shape = box
	pad.add_child(collision)
	current_scene.add_child(pad)
	pad.global_position = Vector3(wheel.global_position.x, 0.04, wheel.global_position.z)
	wheel.rotation.x += 0.37
	var spin: Basis = wheel.basis
	var horizontal := Vector2(wheel.position.x, wheel.position.z)
	await _physics_ticks(30)
	_checks.assert_true(wheel.position.y > start_y + 0.03, "independent wheel rises on pad")
	_checks.assert_true(wheel.basis.is_equal_approx(spin), "suspension preserves TANK-008 wheel spin")
	_checks.assert_eq(Vector2(wheel.position.x, wheel.position.z), horizontal, "only wheel Y moves")
	pad.queue_free()
	await _physics_ticks(120)
	_checks.assert_true(absf(wheel.position.y - start_y) < 0.001, "wheel returns after leaving pad")
	var weapons: Node = body.get_node_or_null("Weapons")
	var temporary_weapons: bool = weapons == null
	if temporary_weapons:
		weapons = TestWeapons.new()
		weapons.name = "Weapons"
		body.add_child(weapons)
	suspension._connect_weapons()
	suspension._connect_weapons()
	var suspension_connections: int = 0
	for connection: Dictionary in weapons.get_signal_connection_list("main_fired"):
		var callback: Callable = connection["callable"]
		if callback.get_object() == suspension:
			suspension_connections += 1
	_checks.assert_eq(suspension_connections, 1, "optional weapon signal connects once")
	var pitch_before: float = visual.rotation.x
	weapons.emit_signal("main_fired")
	await _physics_ticks(6)
	_checks.assert_true(visual.rotation.x > pitch_before + 0.001, "argument-free main_fired kicks visual pitch")
	_checks.assert_true(absf(visual.rotation_degrees.x) <= config["max_pitch_deg"])
	await _physics_ticks(180)
	_checks.assert_true(absf(visual.rotation.x - pitch_before) < 0.001, "recoil settles")
	if temporary_weapons:
		weapons.queue_free()
	body.set_physics_process(true)
