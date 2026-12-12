## CREW-005: 효과 엔진 오토로드 (이름: Effects).
## EffectEngine을 감싸고 DataDB의 effects.json 설정, 이벤트 버스(Events), 게임 시간을 연결한다.
##   Effects.engine.add_source("crew_daniel_okafor", "trait_fuel_saver", "innate", effects)
##   var fuel := Effects.engine.apply("crew_daniel_okafor", "fuel_use", base_l, {"location_tags": ["road"]})
extends Node

const SETTINGS_ID: String = "fxset_default"

var engine := EffectEngine.new()


func _ready() -> void:
	_load_config()
	DataDB.data_reloaded.connect(_load_config)
	engine.connect_bus(Events.bus)


func _process(delta: float) -> void:
	if GameState.state() == GameStateMachine.State.RUN:
		engine.advance(delta)


func _load_config() -> void:
	engine.configure(DataDB.get_record(SETTINGS_ID), DataDB.get_records("effect_keys"))
