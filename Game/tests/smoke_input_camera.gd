## 실제 씬/오토로드 입력 경로 검증: --headless --path Game --script res://tests/smoke_input_camera.gd
extends SceneTree

var _checks := TestCase.new()
var _belt_travel: Array[float] = [0.0, 0.0]
var _minimum_up: float = 1.0


class TestWeapons extends Node:
	signal main_fired(ammo_id: StringName, muzzle_position: Vector3)


## TANK-003 TankWeapons와 같은 인수 없는 main_fired.
class TestWeaponsNoArgs extends Node:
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
	var original_camera_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://data/camera.json")
	# Headless defaults to 64x64; use the real project layout for GUI hit testing.
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	# Allow the sprung hull and camera to settle before comparing zoom offsets.
	await _physics_ticks(150)
	var router: Node = root.get_node("InputRouter")
	var state: Node = root.get_node("GameState")
	var db: Node = root.get_node("DataDB")
	var camera: Camera3D = current_scene.get_node("Camera")
	var tiger: Node3D = current_scene.get_node("Tiger")
	var config: Dictionary = db.get_record("camera_topdown")
	_checks.assert_eq(camera.target, tiger)
	_checks.assert_true(is_equal_approx(camera.global_position.y - tiger.global_position.y, config["default_height_m"]))
	_checks.assert_true(is_equal_approx(camera.global_rotation_degrees.x, -config["pitch_deg"]))
	_checks.assert_true(is_equal_approx(camera.global_rotation_degrees.y, config["yaw_deg"]), "quarter-view yaw")
	_checks.assert_eq(state.state(), GameStateMachine.State.RUN)
	# Compare pure projection against Camera3D's own rays, including off-center points.
	var size: Vector2 = root.get_visible_rect().size
	for fraction: Vector2 in [Vector2(0.5, 0.5), Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
		var screen: Vector2 = size * fraction
		var expected: Variant = GroundProjection.ray_to_ground(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
		var actual: Variant = GroundProjection.screen_to_ground(screen, size, camera.get_camera_transform(), camera.get_camera_projection())
		_checks.assert_true(actual is Vector3 and expected is Vector3 and actual.is_equal_approx(expected), "Camera3D projection")
	# 요 회전 후에도 화면 중앙 광선은 카메라 초점(전차) 지면 위치에 떨어진다.
	var center_hit: Variant = GroundProjection.screen_to_ground(size * 0.5, size, camera.get_camera_transform(), camera.get_camera_projection())
	var focus_ground := Vector3(camera._focus.x, 0.0, camera._focus.z) + Vector3(camera._model.look_ahead.x, 0.0, camera._model.look_ahead.z)
	_checks.assert_true(center_hit is Vector3 and (center_hit - focus_ground).length() < 0.6, "screen center projects to focus after yaw: %s vs %s" % [center_hit, focus_ground])
	# 지면 점을 화면으로 투영했다가 되돌리면 같은 점이 나온다 (포탑 조준 왕복).
	for ground_point: Vector3 in [Vector3(5, 0, -3), Vector3(-4, 0, 6)]:
		var screen_point: Vector2 = camera.unproject_position(ground_point)
		var back: Variant = GroundProjection.screen_to_ground(screen_point, size, camera.get_camera_transform(), camera.get_camera_projection())
		_checks.assert_true(back is Vector3 and (back - ground_point).length() < 0.05, "ground round trip after yaw: %s -> %s" % [ground_point, back])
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
	physics_frame.connect(_sample_attitude.bind(tiger))
	await _check_tank_motion(tiger, db)
	_check_action_camera(camera, config)
	await _check_tank_weapons(tiger, camera, db, state, router)
	await _check_camera_tuner(camera, router, db)
	print("Tiger minimum up dot Y %.6f" % _minimum_up)
	_checks.assert_true(_minimum_up > 0.9, "hull stays upright through steering, impacts and recoil")
	_checks.assert_eq(FileAccess.get_file_as_bytes("res://data/camera.json"), original_camera_bytes, "smoke never modifies camera.json bytes")
	for failure: String in _checks.failures:
		printerr("FAIL runtime input/camera: " + failure)
	print("Runtime input/camera smoke: %d failures" % _checks.failures.size())
	quit(0 if _checks.failures.is_empty() else 1)


func _check_action_camera(camera: Camera3D, config: Dictionary) -> void:
	camera.set_process(false)
	var original_target: Node3D = camera.target
	var body := CharacterBody3D.new()
	current_scene.add_child(body)
	var weapons := TestWeapons.new()
	weapons.name = "Weapons"
	body.add_child(weapons)
	camera.target = body
	camera._update_camera(0.0)
	_checks.assert_eq(camera._model.look_ahead, Vector3.ZERO, "new target resets look-ahead")
	body.velocity = Vector3(10, 0, 0)
	camera._update_camera(0.1)
	var expected: float = 10.0 * config["look_ahead_velocity_factor"] * (1.0 - exp(-config["look_ahead_speed"] * 0.1))
	_checks.assert_true(camera._model.look_ahead.is_equal_approx(Vector3.RIGHT * expected), "CharacterBody3D velocity")
	# 인수가 있는 신호도 느슨하게 연결하며, 갱신/리로드로 중복 연결하지 않는다.
	camera._reload_config()
	weapons.main_fired.emit(&"ammo_test", Vector3.ZERO)
	_checks.assert_true(is_equal_approx(camera._model.trauma, config["fire_shake_strength"]), "main_fired shakes once")
	var focus_before: Vector3 = camera._focus
	camera._update_camera(0.0)
	_checks.assert_eq(camera._focus, focus_before, "render shake does not alter focus")
	_checks.assert_true(not camera._model.shake_offset().is_zero_approx())
	_checks.assert_true(camera.global_position.is_equal_approx(camera._focus + camera._model.look_ahead + camera._model.offset() + camera._model.shake_offset()))
	_checks.assert_true(is_equal_approx(camera.global_rotation.y, deg_to_rad(config["yaw_deg"])), "yaw remains fixed")
	_checks.assert_eq(camera.cutaway_height, INF)
	var rigid := RigidBody3D.new()
	current_scene.add_child(rigid)
	camera.target = rigid
	camera._update_camera(0.0)
	rigid.linear_velocity = Vector3(10, 0, 0)
	camera._update_camera(0.1)
	_checks.assert_true(camera._model.look_ahead.is_equal_approx(Vector3.RIGHT * expected), "RigidBody3D linear velocity")
	rigid.free()
	# 일반 Node3D는 위치 차분. 중간 delta=0 줌 갱신이 차분을 삼키지 않는다.
	var plain := Node3D.new()
	current_scene.add_child(plain)
	camera.target = plain
	camera._update_camera(0.0)
	camera._model.step(Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 10.0)
	weapons.main_fired.emit(&"ammo_test", Vector3.ZERO)
	_checks.assert_eq(camera._model.trauma, 0.0, "old target weapons disconnected")
	plain.position.x += 1.0
	camera._on_zoom_requested(1.0)
	camera._on_zoom_requested(-1.0)
	camera._update_camera(0.1)
	_checks.assert_true(camera._model.look_ahead.is_equal_approx(Vector3.RIGHT * expected), "position difference fallback survives zoom")
	var no_signal := Node.new()
	no_signal.name = "Weapons"
	plain.add_child(no_signal)
	camera._update_camera(0.0)
	_checks.assert_eq(camera._model.trauma, 0.0, "Weapons without main_fired is optional")
	no_signal.free()
	var late_weapons := TestWeapons.new()
	late_weapons.name = "Weapons"
	plain.add_child(late_weapons)
	camera._update_camera(0.0)
	late_weapons.main_fired.emit(&"ammo_test", Vector3.ZERO)
	_checks.assert_true(is_equal_approx(camera._model.trauma, config["fire_shake_strength"]), "late Weapons connects")
	late_weapons.free()
	camera._update_camera(0.0)
	camera._model.trauma = 0.0
	var bare_weapons := TestWeaponsNoArgs.new()
	bare_weapons.name = "Weapons"
	plain.add_child(bare_weapons)
	camera._update_camera(0.0)
	bare_weapons.main_fired.emit()
	_checks.assert_true(is_equal_approx(camera._model.trauma, config["fire_shake_strength"]), "argument-less main_fired connects")
	bare_weapons.free()
	camera._update_camera(0.0)
	plain.free()
	camera._update_camera(0.1)
	camera.target = original_target
	camera._update_camera(0.0)
	camera.set_process(true)
	body.free()


func _physics_ticks(count: int) -> void:
	for tick: int in count:
		await physics_frame
	await process_frame


func _check_camera_tuner(camera: Camera3D, router: Node, db: Node) -> void:
	var tuner: CanvasLayer = current_scene.get_node("CameraTuner")
	var config: Dictionary = db.get_record("camera_topdown")
	_checks.assert_true(not tuner.visible, "tuner starts hidden")
	_key(KEY_F2)
	_key(KEY_F2, false)
	await process_frame
	await process_frame
	_checks.assert_true(tuner.visible, "F2 opens tuner")
	camera.set_process(false)
	camera._model.step(Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 100.0)
	tuner._sliders["fov_deg"].value = 65.0
	_checks.assert_true(is_equal_approx(camera.fov, 65.0), "slider immediately updates FOV")
	tuner._sliders["pitch_deg"].value = 50.0
	_checks.assert_true(is_equal_approx(camera.global_rotation_degrees.x, -50.0), "slider immediately updates pitch")
	tuner._sliders["default_height_m"].value = 13.0
	_checks.assert_eq(camera._model.height, 13.0, "slider updates current height")
	_checks.assert_true(is_equal_approx(camera.global_position.y - camera._focus.y, 13.0), "height reaches Camera3D")
	var before_trauma: float = camera._model.trauma
	tuner.find_child("ShakeTest", true, false).pressed.emit()
	_checks.assert_true(camera._model.trauma > before_trauma, "shake test button")
	tuner._numbers["follow_speed"].value = 1000.0
	_checks.assert_eq(tuner._values["follow_speed"], 1000.0, "numeric input exceeds slider maximum")
	# A unique temporary destination is injected; res://data/camera.json is never written.
	var temp_path: String = "res://.godot/camera_tuner_smoke_%d.json" % Time.get_ticks_usec()
	tuner.save_path = temp_path
	var reloads: Array[bool] = []
	var on_reload: Callable = func() -> void: reloads.append(true)
	db.data_reloaded.connect(on_reload)
	_checks.assert_true(tuner.save_config(), "temporary path save succeeds")
	_checks.assert_eq(reloads.size(), 1, "successful save calls DataDB.reload")
	_checks.assert_true(FileAccess.file_exists(temp_path))
	var saved_bytes: PackedByteArray = FileAccess.get_file_as_bytes(temp_path)
	var saved: Dictionary = JSON.parse_string(saved_bytes.get_string_from_utf8())
	_checks.assert_eq(saved["cameras"][0]["fov_deg"], 65.0)
	_checks.assert_eq(saved["cameras"][0]["follow_speed"], 1000.0)
	tuner._sliders["min_height_m"].value = 25.0
	_checks.assert_eq(tuner._values["default_height_m"], 25.0, "raising min pushes default height up")
	_checks.assert_eq(tuner._numbers["default_height_m"].value, 25.0, "pushed height is shown")
	_checks.assert_true(tuner.save_config(), "min above old default still saves")
	var pushed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(temp_path))
	_checks.assert_eq([pushed["cameras"][0]["min_height_m"], pushed["cameras"][0]["default_height_m"]], [25.0, 25.0])
	saved_bytes = FileAccess.get_file_as_bytes(temp_path)
	tuner._numbers["look_ahead_mouse_deadzone_m"].value = 20.0
	_checks.assert_true(not tuner.save_config(), "deadzone >= full distance refuses save")
	_checks.assert_eq(FileAccess.get_file_as_bytes(temp_path), saved_bytes, "invalid save preserves existing bytes")
	_checks.assert_eq(tuner._status.get_theme_color("font_color"), Color.RED, "validation error is red")
	_checks.assert_true(tuner.revert_config(), "revert uses injected file")
	_checks.assert_eq(camera.fov, 65.0)
	tuner.restore_defaults()
	_checks.assert_eq(camera.fov, config["fov_deg"], "defaults retain startup values after save")
	_checks.assert_eq(camera._model.height, config["default_height_m"])
	tuner.save_path = temp_path + ".invalid"
	tuner._numbers["look_ahead_mouse_deadzone_m"].value = 20.0
	_checks.assert_true(not tuner.save_config())
	_checks.assert_true(not FileAccess.file_exists(tuner.save_path), "invalid save never creates destination")
	tuner.restore_defaults()
	tuner.save_path = "res://data/camera.json"
	DirAccess.remove_absolute(temp_path)
	db.data_reloaded.disconnect(on_reload)
	# Real GUI input: click a slider, then drag out and hide while the button remains down.
	await process_frame
	var actions: Array[StringName] = []
	var zooms: Array[float] = []
	var moves: Array[Vector3] = []
	var on_action: Callable = func(action: StringName) -> void: actions.append(action)
	var on_zoom: Callable = func(steps: float) -> void: zooms.append(steps)
	var on_move: Callable = func(point: Vector3) -> void: moves.append(point)
	router.action_requested.connect(on_action)
	router.zoom_requested.connect(on_zoom)
	router.squad_move_requested.connect(on_move)
	var slider: HSlider = tuner._sliders["fov_deg"]
	var inside: Vector2 = slider.get_global_rect().get_center()
	var outside := Vector2(100, 100)
	_checks.assert_true(root.get_visible_rect().has_point(inside) and tuner._panel.get_global_rect().has_point(inside), "click targets visible slider")
	_click(MOUSE_BUTTON_LEFT, inside)
	await process_frame
	_checks.assert_true(Input.is_action_pressed(&"fire_main"), "raw input is held")
	_checks.assert_true(not router.is_action_pressed(&"fire_main"), "GUI press blocks polled fire")
	_checks.assert_eq(actions, [], "GUI press emits no action_requested")
	_checks.assert_eq(router.mouse_ground_position(), null, "GUI press blocks aim projection")
	_key(KEY_W)
	await process_frame
	_checks.assert_eq(router.tank_movement(), Vector2(0, 1), "WASD works with tuner")
	_key(KEY_W, false)
	_checks.assert_eq(actions, [&"tank_forward"], "only keyboard action passes through")
	actions.clear()
	var motion := InputEventMouseMotion.new()
	motion.position = outside
	motion.global_position = outside
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await process_frame
	_checks.assert_true(not router.is_action_pressed(&"fire_main"), "drag outside remains blocked")
	_key(KEY_F2)
	_key(KEY_F2, false)
	await process_frame
	_checks.assert_true(not tuner.visible, "F2 closes during drag")
	_checks.assert_true(not router.is_action_pressed(&"fire_main"), "hide does not release GUI press ownership")
	_click(MOUSE_BUTTON_LEFT, outside, false)
	_click(MOUSE_BUTTON_LEFT, outside)
	await process_frame
	_checks.assert_true(router.is_action_pressed(&"fire_main"), "next gameplay click is not stuck blocked")
	_checks.assert_eq(actions, [&"fire_main"])
	_click(MOUSE_BUTTON_LEFT, outside, false)
	actions.clear()
	_key(KEY_F2)
	_key(KEY_F2, false)
	await process_frame
	_click(MOUSE_BUTTON_RIGHT, inside)
	await process_frame
	_checks.assert_true(not router.is_action_pressed(&"fire_coax"), "GUI right click blocks coax polling")
	_checks.assert_eq(actions, [])
	_click(MOUSE_BUTTON_RIGHT, inside, false)
	for wheel: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_click(wheel, inside)
		_click(wheel, inside, false)
	await process_frame
	_checks.assert_eq(zooms, [], "panel wheel never zooms camera")
	router.set_mode(InputMode.Mode.SQUAD)
	_click(MOUSE_BUTTON_RIGHT, inside)
	_click(MOUSE_BUTTON_RIGHT, inside, false)
	await process_frame
	_checks.assert_eq(actions, [], "GUI click never requests squad action")
	_checks.assert_eq(moves, [], "GUI click never moves squad")
	router.set_mode(InputMode.Mode.TANK)
	# Toggle also works when paused and when a numeric text editor has focus.
	tuner._numbers["fov_deg"].get_line_edit().grab_focus()
	paused = true
	_key(KEY_F2)
	_key(KEY_F2, false)
	await process_frame
	_checks.assert_true(not tuner.visible, "F2 works paused with numeric focus")
	paused = false
	tuner.restore_defaults()
	camera.set_process(true)
	router.action_requested.disconnect(on_action)
	router.zoom_requested.disconnect(on_zoom)
	router.squad_move_requested.disconnect(on_move)


func _sample_attitude(body: Node3D) -> void:
	_minimum_up = minf(_minimum_up, body.global_basis.y.dot(Vector3.UP))


func _sample_belts(left: float, right: float, delta: float) -> void:
	_belt_travel[0] += left * delta
	_belt_travel[1] += right * delta


func _start_gear_measurement(body: Node3D) -> Dictionary:
	_belt_travel.fill(0.0)
	return _gear_pose(body)


func _check_tank_motion(tiger: Node3D, db: Node) -> void:
	_checks.assert_true(tiger is RigidBody3D, "Tiger uses Jolt rigid body")
	if not tiger is RigidBody3D:
		return
	var body: RigidBody3D = tiger
	var record: Dictionary = db.get_record(body.tank_id)
	var hull: Dictionary = record["hull"]
	var gear: Dictionary = record["running_gear"]
	var shape: CollisionShape3D = body.get_node("HullCollision")
	var dimensions: Array = hull["collision_size_m"]
	var center: Array = hull["collision_center_m"]
	_checks.assert_eq(shape.shape.size, Vector3(dimensions[0], dimensions[1], dimensions[2]))
	_checks.assert_eq(shape.position, Vector3(center[0], center[1], center[2]))
	_checks.assert_eq(body.mass, record["mass_kg"])
	_checks.assert_true(body.center_of_mass.y < shape.position.y)
	_checks.assert_true(body.has_node("Model") and body.has_node("HeadlightL") and body.has_node("HeadlightR"))
	body.tracks_sampled.connect(_sample_belts)
	await _physics_ticks(120)
	await _check_suspension(body, db)
	_check_track_material_isolation(body)
	var pose: Dictionary = _start_gear_measurement(body)
	var before: Vector3 = body.global_position
	var yaw_before: float = body.rotation.y
	_key(KEY_D)
	await _physics_ticks(90)
	var yaw_rate: float = rad_to_deg(body.angular_velocity.y)
	_key(KEY_D, false)
	await _physics_ticks(60)
	var pivot_drift: float = (body.global_position - before).slide(Vector3.UP).length()
	print("D pivot %.3f deg/s, translation %.6f m" % [yaw_rate, pivot_drift])
	_checks.assert_true(body.rotation.y < yaw_before and absf(yaw_rate + hull["turn_rate_dps"]) < 2.0, "D pivots right")
	_checks.assert_true(pivot_drift < 0.01, "pivot stays centered")
	_checks.assert_true(_belt_travel[0] > 0.0 and _belt_travel[1] < 0.0, "opposite belt travel")
	_check_gear_travel(body, pose, _belt_travel[0], _belt_travel[1], gear)
	pose = _start_gear_measurement(body)
	before = body.global_position
	var pitch: float = body.rotation.x
	var forward: Vector3 = (-body.global_basis.z).slide(Vector3.UP).normalized()
	_key(KEY_W)
	await _physics_ticks(60)
	var travel: float = (body.global_position - before).dot(forward)
	_checks.assert_true(travel > 0.5, "W moves in hull-local -Z after turning")
	_checks.assert_eq(body.contact_count(), 16, "all road wheels support hull")
	_checks.assert_true(absf(_belt_travel[0] - travel) < 0.08 and absf(_belt_travel[1] - travel) < 0.08, "belts follow ground speed")
	_check_gear_travel(body, pose, _belt_travel[0], _belt_travel[1], gear)
	pose = _start_gear_measurement(body)
	_checks.assert_true(body.rotation.x > pitch + 0.001, "W acceleration raises physical nose")
	_checks.assert_true(body.get_node("Model").rotation.is_zero_approx(), "no extra visual tilt")
	_checks.assert_eq(shape.rotation, Vector3.ZERO, "collision follows hull")
	var old_box: Shape3D = shape.shape
	var speed_before: float = body.linear_velocity.dot(forward)
	_checks.assert_true(db.reload(), "successful DataDB reload")
	_checks.assert_true(shape.shape != old_box, "data_reloaded rebuilds collision from data")
	_check_gear_travel(body, pose, 0.0, 0.0, gear)
	await _physics_ticks(1)
	_checks.assert_true(body.linear_velocity.dot(forward) >= speed_before, "reload preserves movement")
	_key(KEY_W, false)
	pose = _start_gear_measurement(body)
	before = body.global_position
	await _physics_ticks(10)
	travel = (body.global_position - before).dot(forward)
	_checks.assert_true(travel > 0.0, "coasting continues without input")
	_check_gear_travel(body, pose, _belt_travel[0], _belt_travel[1], gear)
	_key(KEY_S)
	await _physics_ticks(60)
	_checks.assert_true(body.linear_velocity.dot(forward) < 0.0, "S brakes and reverses")
	pose = _start_gear_measurement(body)
	before = body.global_position
	await _physics_ticks(10)
	travel = (body.global_position - before).dot(forward)
	_checks.assert_true(travel < 0.0 and _belt_travel[0] < 0.0 and _belt_travel[1] < 0.0, "reverse has signed negative travel")
	_check_gear_travel(body, pose, _belt_travel[0], _belt_travel[1], gear)
	_key(KEY_S, false)
	await _physics_ticks(180)
	_checks.assert_true(body.linear_velocity.length() < 0.01, "friction brings hull to rest")
	pose = _start_gear_measurement(body)
	await _check_parking(body)
	_check_gear_travel(body, pose, 0.0, 0.0, gear)
	# A temporary wall exercises real Jolt collision and feedback to the model.
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 5, 1)
	wall_collision.shape = wall_box
	wall.add_child(wall_collision)
	current_scene.add_child(wall)
	wall.global_basis = Basis(Vector3.UP, body.rotation.y)
	wall.global_position = body.global_position + forward * (dimensions[2] / 2.0 + 2.0) + Vector3.UP * 2.0
	before = body.global_position
	_key(KEY_W)
	await _physics_ticks(180)
	pose = _start_gear_measurement(body)
	var blocked: Vector3 = body.global_position
	await _physics_ticks(15)
	_check_gear_travel(body, pose, _belt_travel[0], _belt_travel[1], gear)
	_checks.assert_true(body.global_position.distance_to(blocked) < 0.01, "blocked hull stops at wall")
	_checks.assert_true(absf(_belt_travel[0]) < 0.02 and absf(_belt_travel[1]) < 0.02, "only small belt slip under load at wall")
	_key(KEY_W, false)
	_checks.assert_true((body.global_position - before).dot(forward) < 2.0, "hull cannot pass through wall")
	_checks.assert_true(absf((body.global_position - before).dot(forward) - 1.5) < 0.1, "reaches wall")
	_key(KEY_S)
	await _physics_ticks(30)
	_key(KEY_S, false)
	_checks.assert_true(body.linear_velocity.dot(forward) < 0.0, "reverse releases from wall without stored acceleration")
	wall.queue_free()
	body.tracks_sampled.disconnect(_sample_belts)


func _check_parking(body: RigidBody3D) -> void:
	# A separate real Jolt slope, away from the primary input/camera target.
	var slope := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 1, 12)
	collision.shape = box
	slope.add_child(collision)
	var surface := Vector3(30, 6, 0)
	slope.basis = Basis(Vector3.RIGHT, deg_to_rad(15.0))
	slope.position = surface - slope.basis.y * box.size.y * 0.5
	current_scene.add_child(slope)
	var parked: RigidBody3D = load("res://scenes/tank/tiger_tank.tscn").instantiate()
	parked.transform = Transform3D(slope.basis, surface)
	current_scene.add_child(parked)
	var grade_drift: float = 0.0
	var start: Vector3 = body.global_position
	var angles: Vector3 = body.rotation_degrees
	var drift: float = 0.0
	var height: float = 0.0
	var tilt: float = 0.0
	for tick: int in 300:
		await physics_frame
		grade_drift = maxf(grade_drift, (parked.global_position - surface).slide(slope.basis.y).length())
		var offset: Vector3 = body.global_position - start
		drift = maxf(drift, offset.slide(Vector3.UP).length())
		height = maxf(height, absf(offset.y))
		tilt = maxf(tilt, body.rotation_degrees.distance_to(angles))
	print("Idle 300 ticks: peak drift %.8f m, height change %.8f m, angle change %.6f deg" % [drift, height, tilt])
	_checks.assert_true(drift < 0.05 and height < 0.001 and tilt < 0.05, "stationary hull is stable")
	print("Jolt 15 degree grade: peak drift %.8f m" % grade_drift)
	_checks.assert_true(grade_drift < 0.01 and parked.linear_velocity.length() < 0.001, "15 degree parking brake")
	_checks.assert_true(parked.global_basis.y.dot(Vector3.UP) > 0.9 and parked.contact_count() == 16)
	parked.free()
	slope.free()


func _check_tank_weapons(tiger: Node3D, camera: Camera3D, db: Node, state: Node, router: Node) -> void:
	await _physics_ticks(180)
	var weapons: Node3D = tiger.get_node("Weapons")
	var turret: Node3D = tiger.get_node("Model/Tiger/TurretPivot")
	var gun_pivot: Node3D = turret.get_node("GunPivot")
	var recoil: Node3D = gun_pivot.get_node("Gun_Recoil")
	var muzzle: Node3D = recoil.get_node("Muzzle")
	var flash: OmniLight3D = weapons.get_node("MuzzleFlash")
	var audio_player: AudioStreamPlayer3D = weapons.get_node("CannonAudio")
	var tank_data: Dictionary = db.get_record("tank_tiger_test")
	var aim_direction: Vector3 = (-muzzle.global_basis.z).rotated(Vector3.UP, 0.5)
	aim_direction.y = 0.0
	var target: Vector3 = tiger.global_position + aim_direction.normalized() * 40.0
	target.y = 0.0
	var screen: Vector2 = camera.unproject_position(target)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	motion.global_position = screen
	var yaw_before: float = turret.rotation.y
	Input.parse_input_event(motion)
	await _physics_ticks(30)
	var yaw_travel: float = absf(rad_to_deg(wrapf(turret.rotation.y - yaw_before, -PI, PI)))
	_checks.assert_true(yaw_travel > 1.0 and yaw_travel <= 11.0, "mouse aims turret at limited speed")
	await _physics_ticks(180)
	_checks.assert_true(gun_pivot.rotation.x < 0.0, "ground aim depresses Godot -Z barrel")
	_checks.assert_true(gun_pivot.rotation_degrees.x >= tank_data["turret"]["elevation_min"] - 0.001)
	_checks.assert_true((-muzzle.global_basis.z).dot((router.mouse_ground_position() - muzzle.global_position).normalized()) > 0.98, "actual muzzle axis follows target")
	# Catch every cone sample on a real collider, well outside the firing hull.
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 12, 1)
	collision.shape = box
	wall.add_child(collision)
	current_scene.add_child(wall)
	wall.global_basis = muzzle.global_basis
	wall.global_position = muzzle.global_position - muzzle.global_basis.z * 8.0
	var main_shots: Array[int] = []
	var coax_shots: Array[int] = []
	var shell_hits: Array[Dictionary] = []
	var coax_hits: Array[Vector3] = []
	weapons.main_fired.connect(func() -> void: main_shots.append(1))
	weapons.coax_fired.connect(func() -> void: coax_shots.append(1))
	weapons.shell_impact.connect(func(position: Vector3, normal: Vector3, ammo_id: String) -> void:
		shell_hits.append({"position": position, "normal": normal, "ammo_id": ammo_id}))
	weapons.coax_hit.connect(func(position: Vector3, _normal: Vector3) -> void: coax_hits.append(position))
	await _physics_ticks(2)
	var before: Vector3 = tiger.global_position
	var backwards: Vector3 = muzzle.global_basis.z
	var pitch_before: float = tiger.rotation.x
	_click(MOUSE_BUTTON_LEFT, screen)
	_click(MOUSE_BUTTON_LEFT, screen, false)
	await _physics_ticks(1)
	_checks.assert_eq(main_shots.size(), 1, "short left click fires once")
	_checks.assert_eq(shell_hits.size(), 1, "main ray hits world, excludes own hull")
	if not shell_hits.is_empty():
		_checks.assert_eq(shell_hits[0]["ammo_id"], tank_data["weapons"][0]["ammo"][0])
		_checks.assert_true(shell_hits[0]["normal"].length() > 0.99)
		_checks.assert_true(shell_hits[0]["position"].distance_to(muzzle.global_position) > 5.0)
	_checks.assert_true(recoil.position.z > 0.0, "recoil moves backwards in +Z")
	_checks.assert_true(flash.visible and flash.global_position.is_equal_approx(muzzle.global_position))
	_checks.assert_true(audio_player.playing, "cannon audio starts with shot")
	_checks.assert_true(weapons.reload_progress < 0.02)
	_click(MOUSE_BUTTON_LEFT, screen)
	await _physics_ticks(10)
	_click(MOUSE_BUTTON_LEFT, screen, false)
	_checks.assert_eq(main_shots.size(), 1, "reload blocks held main fire")
	_checks.assert_true((tiger.global_position - before).dot(backwards) > 0.01, "shot pushes hull opposite muzzle")
	_checks.assert_true(absf(tiger.rotation.x - pitch_before) > 0.001, "muzzle impulse pitches physical hull")
	_checks.assert_true(not flash.visible, "flash expires")
	_checks.assert_true(db.reload())
	_checks.assert_true(weapons.reload_progress < 0.1, "data reload does not reload cannon")
	# Pause freezes timers and prevents queued firing.
	state.toggle_pause()
	var remaining: float = weapons.gun.reload_remaining
	_click(MOUSE_BUTTON_LEFT, screen)
	_click(MOUSE_BUTTON_LEFT, screen, false)
	await process_frame
	await process_frame
	_checks.assert_eq(weapons.gun.reload_remaining, remaining)
	state.toggle_pause()
	_click(MOUSE_BUTTON_RIGHT, screen)
	await _physics_ticks(60)
	_click(MOUSE_BUTTON_RIGHT, screen, false)
	_checks.assert_true(coax_shots.size() >= 10 and coax_shots.size() <= 11, "held coax follows 600 RPM")
	_checks.assert_eq(coax_hits.size(), coax_shots.size(), "each coax ray emits hit")
	_checks.assert_true(recoil.position.is_zero_approx(), "barrel returns to rest")
	router.set_mode(InputMode.Mode.SQUAD)
	var coax_count: int = coax_shots.size()
	_click(MOUSE_BUTTON_LEFT, screen)
	_click(MOUSE_BUTTON_RIGHT, screen)
	await _physics_ticks(10)
	_click(MOUSE_BUTTON_LEFT, screen, false)
	_click(MOUSE_BUTTON_RIGHT, screen, false)
	_checks.assert_eq(main_shots.size(), 1)
	_checks.assert_eq(coax_shots.size(), coax_count, "squad orders do not fire")
	router.set_mode(InputMode.Mode.TANK)
	await _physics_ticks(ceili(weapons.gun.reload_remaining * Engine.physics_ticks_per_second) + 2)
	_checks.assert_eq(weapons.reload_progress, 1.0)
	_click(MOUSE_BUTTON_LEFT, screen)
	_click(MOUSE_BUTTON_LEFT, screen, false)
	await _physics_ticks(1)
	_checks.assert_eq(main_shots.size(), 2, "main fires again after reload")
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
			# TANK-007 서스펜션이 position.y를 움직이므로 수평 피벗만 비교한다.
			_checks.assert_true(is_equal_approx(actual.origin.x, original.origin.x) and is_equal_approx(actual.origin.z, original.origin.z), node_name + " pivot unchanged")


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

func _check_suspension(body: RigidBody3D, db: Node) -> void:
	var config: Dictionary = db.get_record(body.tank_id)["suspension"]
	_checks.assert_eq(body.contact_count(), int(config["wheels_per_side"]) * 2)
	var shape: CollisionShape3D = body.get_node("HullCollision")
	var half_size: Vector3 = shape.shape.size * 0.5
	_checks.assert_true(shape.global_position.y > shape.global_basis.transposed().y.abs().dot(half_size), "hull box clears ground")
	var wheel: Node3D = body.get_node("Model/Tiger/Hull2/Wheel_L_01")
	var start_y: float = wheel.position.y
	var rest_y: float = start_y - body.wheel_compression(0)
	var horizontal := Vector2(wheel.position.x, wheel.position.z)
	var pad := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.25, 0.08, 0.25)
	collision.shape = box
	pad.add_child(collision)
	current_scene.add_child(pad)
	pad.global_position = Vector3(wheel.global_position.x, 0.04, wheel.global_position.z)
	await _physics_ticks(30)
	_checks.assert_true(wheel.position.y > start_y + 0.03, "independent wheel rises on pad")
	_checks.assert_true(is_equal_approx(wheel.position.y, rest_y + body.wheel_compression(0)), "physical travel drives wheel Y")
	_checks.assert_eq(Vector2(wheel.position.x, wheel.position.z), horizontal, "only wheel Y moves")
	pad.queue_free()
	await _physics_ticks(150)
	_checks.assert_true(absf(wheel.position.y - start_y) < 0.001, "wheel returns after leaving pad")
