extends TestCase


func test_fnv_known_value() -> void:
	# FNV-1a 64 of "a" = 0xaf63dc4c8601ec8c
	assert_eq(SeededRng.fnv1a64("a"), -5808556873153909620)


func test_same_seed_same_sequence() -> void:
	var a := SeededRng.make_rng(1234, "map")
	var b := SeededRng.make_rng(1234, "map")
	for i in 20:
		assert_eq(a.randi(), b.randi())


func test_streams_are_independent() -> void:
	assert_ne(SeededRng.derive_seed(1234, "map"), SeededRng.derive_seed(1234, "loot"))
	assert_ne(SeededRng.derive_seed(1234, "map"), SeededRng.derive_seed(1235, "map"))
