extends RefCounted
## Base class for unit tests.
## Test files: tests/unit/test_<thing>.gd, starting with `extends "res://tests/test_case.gd"`,
## one method per case named test_<behaviour>(). Each test gets a fresh instance.
## GDScript has no exceptions, so assertions record failures instead of stopping the test.

var failures: PackedStringArray = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		fail(_with_context("expected true, got false", message))


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		fail(_with_context("expected false, got true", message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if not _values_equal(actual, expected):
		fail(_with_context("expected %s, got %s" % [var_to_str(expected), var_to_str(actual)], message))


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	if _values_equal(actual, unexpected):
		fail(_with_context("expected anything but %s" % var_to_str(unexpected), message))


func assert_almost_eq(actual: float, expected: float, tolerance: float = 0.0001, message: String = "") -> void:
	if absf(actual - expected) > tolerance:
		fail(_with_context("expected %s ± %s, got %s" % [expected, tolerance, actual], message))


static func _values_equal(a: Variant, b: Variant) -> bool:
	var ta: int = typeof(a)
	var tb: int = typeof(b)
	if ta == tb:
		return a == b
	var numeric: Array[int] = [TYPE_INT, TYPE_FLOAT]
	if ta in numeric and tb in numeric:
		return float(a) == float(b)
	return false


static func _with_context(detail: String, message: String) -> String:
	return detail if message.is_empty() else "%s — %s" % [detail, message]
