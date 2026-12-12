## CORE-002: 게임 루프 오토로드 (이름: GameState).
## 런 시작/종료, 일시정지를 관리하고 다른 시스템에 시그널로 알린다.
extends Node

signal state_changed(from: GameStateMachine.State, to: GameStateMachine.State)
signal run_started(run_seed: int)
signal run_ended(result: StringName)

const State := GameStateMachine.State

var machine := GameStateMachine.new()
var run_seed: int = 0
var last_result: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	machine.state_changed.connect(_on_machine_state_changed)


func state() -> GameStateMachine.State:
	return machine.state


func goto_menu() -> bool:
	return machine.transition(State.MENU)


## seed_value < 0 이면 무작위 시드로 시작한다.
func start_run(seed_value: int = -1) -> bool:
	if not machine.can_transition(State.RUN) or machine.state == State.PAUSED:
		return false
	run_seed = seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFF
	Rng.set_run_seed(run_seed)
	machine.transition(State.RUN)
	run_started.emit(run_seed)
	return true


## result: &"escaped" | &"wiped" | &"abandoned"
func end_run(result: StringName) -> bool:
	if not machine.transition(State.GAME_OVER):
		return false
	last_result = result
	run_ended.emit(result)
	return true


func toggle_pause() -> bool:
	match machine.state:
		State.RUN:
			return machine.transition(State.PAUSED)
		State.PAUSED:
			return machine.transition(State.RUN)
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and toggle_pause():
		get_viewport().set_input_as_handled()


func _on_machine_state_changed(from: GameStateMachine.State, to: GameStateMachine.State) -> void:
	if is_inside_tree():
		get_tree().paused = to == State.PAUSED
	state_changed.emit(from, to)
