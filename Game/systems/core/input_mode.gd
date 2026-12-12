## CORE-003: 모드 전이와 액션 소유권. 노드/Input 싱글턴에 의존하지 않는다.
class_name InputMode
extends RefCounted

signal mode_changed(from: Mode, to: Mode)

enum Mode { TANK, SQUAD }

const TANK_ACTIONS: Array[StringName] = [
	&"tank_forward", &"tank_back", &"tank_left", &"tank_right",
	&"turret_aim", &"fire_main", &"fire_coax",
]
const SQUAD_ACTIONS: Array[StringName] = [
	&"squad_select_1", &"squad_select_2", &"squad_select_3", &"squad_select_4", &"squad_move",
]
const SHARED_ACTIONS: Array[StringName] = [&"toggle_mode", &"zoom_in", &"zoom_out", &"pause"]

## 읽기 전용. 변경은 transition()/toggle()로만 해서 mode_changed가 항상 발생하게 한다.
var mode: Mode = Mode.TANK:
	get:
		return _mode
	set(_value):
		push_error("InputMode.mode is read-only; use transition()")

var _mode: Mode = Mode.TANK


func transition(to: Mode) -> bool:
	if to not in [Mode.TANK, Mode.SQUAD] or to == _mode:
		return false
	var previous: Mode = _mode
	_mode = to
	mode_changed.emit(previous, _mode)
	return true


func toggle() -> void:
	transition(Mode.SQUAD if _mode == Mode.TANK else Mode.TANK)


func allows_action(action: StringName) -> bool:
	if action in SHARED_ACTIONS:
		return true
	return action in (TANK_ACTIONS if _mode == Mode.TANK else SQUAD_ACTIONS)
