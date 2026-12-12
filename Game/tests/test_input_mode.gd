extends TestCase


func test_initial_mode_and_transitions_emit_once() -> void:
	var model := InputMode.new()
	var events: Array = []
	model.mode_changed.connect(func(from: InputMode.Mode, to: InputMode.Mode) -> void: events.append([from, to]))
	assert_eq(model.mode, InputMode.Mode.TANK)
	assert_true(not model.transition(InputMode.Mode.TANK))
	model.toggle()
	assert_eq(model.mode, InputMode.Mode.SQUAD)
	assert_true(not model.transition(InputMode.Mode.SQUAD))
	model.toggle()
	assert_eq(events, [[InputMode.Mode.TANK, InputMode.Mode.SQUAD], [InputMode.Mode.SQUAD, InputMode.Mode.TANK]])


func test_mode_owns_actions_and_right_click_is_exclusive() -> void:
	var model := InputMode.new()
	for mode_value: InputMode.Mode in [InputMode.Mode.TANK, InputMode.Mode.SQUAD]:
		model.transition(mode_value)
		for action: StringName in InputMode.TANK_ACTIONS:
			assert_eq(model.allows_action(action), mode_value == InputMode.Mode.TANK, action)
		for action: StringName in InputMode.SQUAD_ACTIONS:
			assert_eq(model.allows_action(action), mode_value == InputMode.Mode.SQUAD, action)
		for action: StringName in InputMode.SHARED_ACTIONS:
			assert_true(model.allows_action(action), action)
		assert_true(not model.allows_action(&"unknown"))
		assert_ne(model.allows_action(&"fire_coax"), model.allows_action(&"squad_move"))


func test_pc_input_map() -> void:
	var keys: Dictionary = {
		"tank_forward": KEY_W, "tank_back": KEY_S, "tank_left": KEY_A, "tank_right": KEY_D,
		"toggle_mode": KEY_TAB, "squad_select_1": KEY_1, "squad_select_2": KEY_2,
		"squad_select_3": KEY_3, "squad_select_4": KEY_4, "pause": KEY_ESCAPE,
	}
	for action: String in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		assert_true(InputMap.event_is_action(event, action), action)
	var buttons: Dictionary = {
		"fire_main": MOUSE_BUTTON_LEFT, "fire_coax": MOUSE_BUTTON_RIGHT, "squad_move": MOUSE_BUTTON_RIGHT,
		"zoom_in": MOUSE_BUTTON_WHEEL_UP, "zoom_out": MOUSE_BUTTON_WHEEL_DOWN,
	}
	for action: String in buttons:
		var event := InputEventMouseButton.new()
		event.button_index = buttons[action]
		assert_true(InputMap.event_is_action(event, action), action)
	assert_true(InputMap.has_action("turret_aim"))
	assert_true(InputMap.action_get_events("turret_aim").is_empty(), "mouse position, not a button")
