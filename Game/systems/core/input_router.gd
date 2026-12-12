## CORE-003: PC 입력 어댑터. 게임 플레이는 Input 대신 이 인터페이스를 사용한다.
extends Node

signal mode_changed(from: InputMode.Mode, to: InputMode.Mode)
signal action_requested(action: StringName)
signal squad_selected(slot: int)
signal squad_move_requested(ground_position: Vector3)
signal zoom_requested(steps: float)

var _mode := InputMode.new()


func _ready() -> void:
	_mode.mode_changed.connect(_on_mode_changed)
	GameState.run_started.connect(_on_run_started)


func mode() -> InputMode.Mode:
	return _mode.mode


func set_mode(to: InputMode.Mode) -> bool:
	return _mode.transition(to)


## RUN 이외에는 정지/사격 해제 값을 반환한다. x=선회, y=전진(+)/후진(-).
func tank_movement() -> Vector2:
	if not _gameplay_enabled() or mode() != InputMode.Mode.TANK:
		return Vector2.ZERO
	return Vector2(Input.get_axis("tank_left", "tank_right"), Input.get_axis("tank_back", "tank_forward"))


## 연속 사격용. 우클릭의 두 액션은 모드에 따라 상호 배타적이다.
func is_action_pressed(action: StringName) -> bool:
	return _gameplay_enabled() and _mode.allows_action(action) and Input.is_action_pressed(action)


func mouse_ground_position() -> Variant:
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = viewport.get_camera_3d()
	if camera == null:
		return null
	return GroundProjection.screen_to_ground(viewport.get_mouse_position(), viewport.get_visible_rect().size,
		camera.get_camera_transform(), camera.get_camera_projection())


func _gameplay_enabled() -> bool:
	return GameState.state() == GameState.State.RUN and not get_tree().paused


func _unhandled_input(event: InputEvent) -> void:
	if not _gameplay_enabled() or event.is_echo():
		return
	if event.is_action_pressed("toggle_mode"):
		_mode.toggle()
	elif event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out"):
		var steps: float = 1.0 if event.is_action_pressed("zoom_in") else -1.0
		if event is InputEventMouseButton and event.factor > 0.0:
			steps *= event.factor
		zoom_requested.emit(steps)
	else:
		var actions: Array[StringName] = InputMode.TANK_ACTIONS if mode() == InputMode.Mode.TANK else InputMode.SQUAD_ACTIONS
		for action: StringName in actions:
			if not event.is_action_pressed(action):
				continue
			if action == &"squad_move":
				var point: Variant = mouse_ground_position()
				if point != null:
					squad_move_requested.emit(point)
			elif action in InputMode.SQUAD_ACTIONS:
				squad_selected.emit(InputMode.SQUAD_ACTIONS.find(action) + 1)
			action_requested.emit(action)
			get_viewport().set_input_as_handled()
			return
		return
	get_viewport().set_input_as_handled()


func _on_mode_changed(from: InputMode.Mode, to: InputMode.Mode) -> void:
	mode_changed.emit(from, to)


func _on_run_started(_run_seed: int) -> void:
	set_mode(InputMode.Mode.TANK)
