## 실제 씬/오토로드 입력 경로 검증: --headless --path Game --script res://tests/smoke_input_camera.gd
extends SceneTree

var _checks := TestCase.new()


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
	await _check_tank_motion(tiger, db)
	_check_action_camera(camera, config)
	await _check_tank_weapons(tiger, camera, db, state, router)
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
