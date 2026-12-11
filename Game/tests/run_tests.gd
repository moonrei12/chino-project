## 헤드리스 테스트 러너.
## 실행: godot --headless --path Game --script res://tests/run_tests.gd
## res://tests/ 아래 test_*.gd 파일의 test_ 로 시작하는 메서드를 모두 실행한다.
## 각 테스트 파일은 RefCounted를 상속하고 TestCase의 assert 함수를 쓴다.
extends SceneTree


func _initialize() -> void:
	var failed := 0
	var passed := 0
	for file in DirAccess.get_files_at("res://tests/"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + file)
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var case = script.new()
			case.call(name)
			if case.failures.is_empty():
				passed += 1
				print("  PASS %s.%s" % [file, name])
			else:
				failed += 1
				for f in case.failures:
					printerr("  FAIL %s.%s: %s" % [file, name, f])
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
