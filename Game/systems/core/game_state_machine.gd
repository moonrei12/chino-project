## CORE-002: 게임 상태 머신 (엔진 노드와 무관한 순수 로직).
## 오토로드 GameState가 이 클래스를 감싸서 씬 트리 일시정지 등을 처리한다.
class_name GameStateMachine
extends RefCounted

signal state_changed(from: State, to: State)

enum State { BOOT, MENU, RUN, PAUSED, GAME_OVER }

## 허용된 전이. 여기 없는 전이는 거부한다.
const TRANSITIONS := {
	State.BOOT: [State.MENU, State.RUN],
	State.MENU: [State.RUN],
	State.RUN: [State.PAUSED, State.GAME_OVER, State.MENU],
	State.PAUSED: [State.RUN, State.MENU],
	State.GAME_OVER: [State.MENU, State.RUN],
}

var state: State = State.BOOT


func can_transition(to: State) -> bool:
	return to in TRANSITIONS.get(state, [])


## 전이에 성공하면 true. 허용되지 않으면 상태를 바꾸지 않고 false.
func transition(to: State) -> bool:
	if not can_transition(to):
		push_warning("GameStateMachine: %s -> %s 전이 불가" % [State.keys()[state], State.keys()[to]])
		return false
	var from := state
	state = to
	state_changed.emit(from, to)
	return true


static func state_name(s: State) -> String:
	return State.keys()[s]
