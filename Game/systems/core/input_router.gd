## CORE-003: PC 입력 어댑터. 게임 플레이는 Input 대신 이 인터페이스를 사용한다.
extends Node

signal mode_changed(from: InputMode.Mode, to: InputMode.Mode)
signal action_requested(action: StringName)
signal squad_selected(slot: int)
signal squad_move_requested(ground_position: Vector3)
signal zoom_requested(steps: float)

var _mode := InputMode.new()
var _mouse_regions: Array[WeakRef] = []
var _gui_mouse_buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	for binding: InputEvent in InputMap.action_get_events(action):
		if binding is InputEventMouseButton and _gui_mouse_buttons.has(binding.button_index):
			return false
	return _gameplay_enabled() and _mode.allows_action(action) and Input.is_action_pressed(action)


func mouse_ground_position() -> Variant:
	var viewport: Viewport = get_viewport()
	if not _gui_mouse_buttons.is_empty() or _over_mouse_region(viewport.get_mouse_position()):
		return null
	var camera: Camera3D = viewport.get_camera_3d()
	if camera == null:
		return null
	return GroundProjection.screen_to_ground(viewport.get_mouse_position(), viewport.get_visible_rect().size,
		camera.get_camera_transform(), camera.get_camera_projection())


func _gameplay_enabled() -> bool:
	return GameState.state() == GameState.State.RUN and not get_tree().paused


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse and (_over_mouse_region(event.position) or not _gui_mouse_buttons.is_empty()):
		get_viewport().set_input_as_handled()
		return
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


## GUI 영역은 약한 참조로 등록한다. 숨김/해제 후에도 시작된 누름은 release까지 차단한다.
func register_mouse_region(control: Control) -> void:
	_mouse_regions.append(weakref(control))


func unregister_mouse_region(control: Control) -> void:
	_mouse_regions = _mouse_regions.filter(func(ref: WeakRef) -> bool: return ref.get_ref() != null and ref.get_ref() != control)


func _over_mouse_region(point: Vector2) -> bool:
	for ref: WeakRef in _mouse_regions:
		var control: Control = ref.get_ref()
		if is_instance_valid(control) and control.is_visible_in_tree() and control.get_global_rect().has_point(point):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if not event.pressed:
			_gui_mouse_buttons.erase(event.button_index)
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] and _over_mouse_region(event.position):
			_gui_mouse_buttons[event.button_index] = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_gui_mouse_buttons.clear()
