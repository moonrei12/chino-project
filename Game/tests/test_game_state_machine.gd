extends TestCase

const S := GameStateMachine.State


func test_starts_in_boot() -> void:
	assert_eq(GameStateMachine.new().state, S.BOOT)


func test_run_pause_resume_gameover() -> void:
	var m := GameStateMachine.new()
	assert_true(m.transition(S.MENU))
	assert_true(m.transition(S.RUN))
	assert_true(m.transition(S.PAUSED))
	assert_true(m.transition(S.RUN))
	assert_true(m.transition(S.GAME_OVER))
	assert_eq(m.state, S.GAME_OVER)


func test_rejects_invalid_transition() -> void:
	var m := GameStateMachine.new()
	assert_true(not m.transition(S.PAUSED), "BOOT에서 바로 일시정지 불가")
	assert_eq(m.state, S.BOOT)
	m.transition(S.MENU)
	assert_true(not m.transition(S.GAME_OVER), "메뉴에서 게임오버 불가")


func test_emits_signal() -> void:
	var m := GameStateMachine.new()
	var log: Array = []
	m.state_changed.connect(func(a, b): log.append([a, b]))
	m.transition(S.RUN)
	assert_eq(log, [[S.BOOT, S.RUN]])
