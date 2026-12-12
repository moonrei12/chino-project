## CORE-001: 개발용 메인 씬. 바로 런을 시작하고 상태·시드를 표시한다.
## 메뉴(CORE-002 이후 UI), 전차 조작(TANK-001)은 각 작업에서 교체한다.
extends Node3D

@onready var _label: Label = $HUD/Status


func _ready() -> void:
	GameState.state_changed.connect(func(_a, _b): _refresh())
	InputRouter.mode_changed.connect(func(_a, _b): _refresh())
	GameState.start_run()
	_refresh()


func _refresh() -> void:
	_label.text = "상태: %s   시드: %d   모드: %s   (Tab: 모드 / 휠: 줌 / Esc: 일시정지)" % [
		GameStateMachine.state_name(GameState.state()), GameState.run_seed,
		"전차 조종" if InputRouter.mode() == InputMode.Mode.TANK else "분대 지휘"]
