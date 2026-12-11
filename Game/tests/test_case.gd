## 테스트 기반 클래스. 실패는 예외 대신 failures에 쌓는다.
class_name TestCase
extends RefCounted

var failures: Array[String] = []


func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append("expected true. " + msg)


func assert_eq(actual, expected, msg: String = "") -> void:
	if actual != expected:
		failures.append("expected %s, got %s. %s" % [str(expected), str(actual), msg])


func assert_ne(actual, other, msg: String = "") -> void:
	if actual == other:
		failures.append("expected not %s. %s" % [str(other), msg])
