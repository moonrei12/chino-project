## CORE-005: 시드 난수 서비스 오토로드 (이름: Rng).
## 모든 시스템은 randi()/randf() 대신 Rng.stream("map") 처럼 자기 이름의 스트림을 쓴다.
## 스트림을 나누면 한 시스템의 난수 호출 횟수가 바뀌어도 다른 시스템 결과(예: 맵)가 바뀌지 않는다.
extends Node

var run_seed: int = 0
var _streams: Dictionary = {}


func set_run_seed(value: int) -> void:
	run_seed = value
	_streams.clear()


## 같은 이름이면 같은 RandomNumberGenerator 인스턴스를 돌려준다.
func stream(stream_name: String) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		_streams[stream_name] = SeededRng.make_rng(run_seed, stream_name)
	return _streams[stream_name]


## 상태를 공유하지 않는 새 RNG (예: 청크 좌표별 생성 "map/chunk_3_-2").
func fresh(stream_name: String) -> RandomNumberGenerator:
	return SeededRng.make_rng(run_seed, stream_name)
