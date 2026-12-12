## 실제 씬/오토로드 입력 경로 검증: --headless --path Game --script res://tests/smoke_input_camera.gd
extends SceneTree

var _checks := TestCase.new()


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
	var gear: Dictionary = db.get_record("tank_tiger_test")["running_gear"]
	var shape: CollisionShape3D = body.get_node("HullCollision")
	var dimensions: Array = hull["collision_size_m"]
	var center: Array = hull["collision_center_m"]
	_checks.assert_eq(shape.shape.size, Vector3(dimensions[0], dimensions[1], dimensions[2]))
	_checks.assert_eq(shape.position, Vector3(center[0], center[1], center[2]))
	_checks.assert_true(body.has_node("Model") and body.has_node("HeadlightL") and body.has_node("HeadlightR"))
	await _physics_ticks(30)
	_check_track_material_isolation(body)
	var pose: Dictionary = _gear_pose(body)
	var before: Vector3 = body.global_position
	var yaw_before: float = body.rotation.y
	_key(KEY_D)
	await _physics_ticks(30)
	_key(KEY_D, false)
	await _physics_ticks(30)
	_checks.assert_true(body.rotation.y < yaw_before, "D pivots right")
	_checks.assert_true(Vector2(body.position.x - before.x, body.position.z - before.z).length() < 0.01, "pivot has no translation")
	var differential: float = (body.rotation.y - yaw_before) * gear["track_width_m"] / 2.0
	_check_gear_travel(body, pose, -differential, differential, gear)
	pose = _gear_pose(body)
	before = body.global_position
	var forward: Vector3 = -body.global_basis.z
	_key(KEY_W)
	await _physics_ticks(60)
	_checks.assert_true((body.global_position - before).dot(forward) > 0.5, "W moves in hull-local -Z after turning")
	_checks.assert_true(body.is_on_floor(), "hull rests on the ground")
	var travel: float = (body.global_position - before).dot(forward)
	_check_gear_travel(body, pose, travel, travel, gear)
	pose = _gear_pose(body)
	var old_box: Shape3D = shape.shape
	var speed_before: float = body.velocity.dot(forward)
	_checks.assert_true(db.reload(), "successful DataDB reload")
	_checks.assert_true(shape.shape != old_box, "data_reloaded rebuilds collision from data")
	_check_gear_travel(body, pose, 0.0, 0.0, gear)
	await _physics_ticks(1)
	_checks.assert_true(body.velocity.dot(forward) >= speed_before, "reload preserves movement")
	_key(KEY_W, false)
	pose = _gear_pose(body)
	before = body.global_position
	await _physics_ticks(10)
	travel = (body.global_position - before).dot(forward)
	_checks.assert_true(travel > 0.0, "coasting continues without input")
	_check_gear_travel(body, pose, travel, travel, gear)
	_key(KEY_S)
	await _physics_ticks(60)
	_checks.assert_true(body.velocity.dot(forward) < 0.0, "S brakes and reverses")
	pose = _gear_pose(body)
	before = body.global_position
	await _physics_ticks(10)
	travel = (body.global_position - before).dot(forward)
	_checks.assert_true(travel < 0.0, "reverse has signed negative travel")
	_check_gear_travel(body, pose, travel, travel, gear)
	_key(KEY_S, false)
	await _physics_ticks(180)
	_checks.assert_true(body.velocity.length() < 0.01, "friction brings hull to rest")
	pose = _gear_pose(body)
	await _physics_ticks(10)
	_check_gear_travel(body, pose, 0.0, 0.0, gear)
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
	pose = _gear_pose(body)
	await _physics_ticks(15)
	_check_gear_travel(body, pose, 0.0, 0.0, gear)
	_key(KEY_W, false)
	_checks.assert_true((body.global_position - before).dot(forward) < 2.0, "hull cannot pass through wall")
	_checks.assert_true(body.velocity.length() < 0.01, "blocked hull loses drive speed")
	_key(KEY_S)
	await _physics_ticks(30)
	_key(KEY_S, false)
	_checks.assert_true(body.velocity.dot(forward) < 0.0, "reverse releases from wall without stored acceleration")
	wall.queue_free()


func _gear_pose(tiger: Node3D) -> Dictionary:
	var pose: Dictionary = {}
	for suffix: String in ["L", "R"]:
		var names: Array[String] = ["Sprocket_" + suffix, "Idler_" + suffix]
		for index: int in range(1, 9):
			names.append("Wheel_%s_%02d" % [suffix, index])
		for node_name: String in names:
			var wheel: Node3D = tiger.get_node("Model").find_child(node_name, true, false)
			pose[node_name] = wheel.transform
		var track: MeshInstance3D = tiger.get_node("Model").find_child("Track_" + suffix, true, false)
		var material: BaseMaterial3D = track.get_surface_override_material(0)
		pose["Track_" + suffix] = material.uv1_offset
	return pose


func _check_gear_travel(tiger: Node3D, before: Dictionary, left_m: float, right_m: float, gear: Dictionary) -> void:
	var after: Dictionary = _gear_pose(tiger)
	for node_name: String in before:
		var distance: float = left_m if "_L" in node_name else right_m
		if node_name.begins_with("Track_"):
			var expected: float = fposmod(before[node_name].y - distance * gear["track_uv_per_m"], 1.0)
			# Circular comparison also handles rounding across the texture seam.
			_checks.assert_true(absf(wrapf(after[node_name].y - expected, -0.5, 0.5)) < 0.0001, node_name + " measured V scroll")
			_checks.assert_eq(after[node_name].x, before[node_name].x, node_name + " U unchanged")
		else:
			var radius_key: String = "roadwheel_radius_m"
			if node_name.begins_with("Sprocket_"):
				radius_key = "sprocket_radius_m"
			elif node_name.begins_with("Idler_"):
				radius_key = "idler_radius_m"
			var original: Transform3D = before[node_name]
			var actual: Transform3D = after[node_name]
			var expected_basis: Basis = Basis(Vector3.RIGHT, -distance / gear[radius_key]) * original.basis
			_checks.assert_true(actual.basis.is_equal_approx(expected_basis), node_name + " measured -X spin")
			_checks.assert_eq(actual.origin, original.origin, node_name + " pivot unchanged")


func _check_track_material_isolation(tiger: Node3D) -> void:
	var packed: PackedScene = load("res://scenes/tank/tiger_tank.tscn")
	var other: Node3D = packed.instantiate()
	other.process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.add_child(other)
	var materials: Array[BaseMaterial3D] = []
	for instance: Node3D in [tiger, other]:
		for suffix: String in ["L", "R"]:
			var track: MeshInstance3D = instance.get_node("Model").find_child("Track_" + suffix, true, false)
			var material: BaseMaterial3D = track.get_surface_override_material(0)
			var imported: BaseMaterial3D = track.mesh.surface_get_material(0)
			_checks.assert_true(material != imported, "imported material is not mutated")
			_checks.assert_true(material not in materials, "material unique per side and tank")
			_checks.assert_eq(material.albedo_texture, imported.albedo_texture, "albedo preserved")
			_checks.assert_eq(material.normal_texture, imported.normal_texture, "normal preserved")
			_checks.assert_eq(imported.uv1_offset, Vector3.ZERO, "shared UV remains at rest")
			materials.append(material)
	other.free()
