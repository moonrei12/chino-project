## CORE-005: 시드 파생 규칙 (순수 로직).
## 런 시드 하나에서 시스템별 독립 시드를 만든다. 같은 런 시드 + 같은 이름 -> 항상 같은 시드.
## 엔진 버전과 무관하게 같은 값을 내도록 자체 FNV-1a 해시를 쓴다.
class_name SeededRng
extends RefCounted

const FNV_OFFSET := -3750763034362895579 # 0xcbf29ce484222325
const FNV_PRIME := 1099511628211


static func fnv1a64(text: String) -> int:
	var h: int = FNV_OFFSET
	for b in text.to_utf8_buffer():
		h = h ^ b
		h = h * FNV_PRIME # int 오버플로는 64비트 랩어라운드
	return h


static func derive_seed(run_seed: int, stream_name: String) -> int:
	return fnv1a64("%d:%s" % [run_seed, stream_name])


static func make_rng(run_seed: int, stream_name: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive_seed(run_seed, stream_name)
	return rng
