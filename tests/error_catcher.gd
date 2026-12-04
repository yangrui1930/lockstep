extends Logger
## Collects engine and script errors (e.g. calling a method on null) while it is
## registered with OS.add_logger(). GDScript has no exceptions: a function that
## hits an error just stops, so this is how the test tools notice.
## Used by tests/run_tests.gd and tests/smoke_scenes.gd.

var _errors: PackedStringArray = []
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if not rationale.is_empty() else code
	_mutex.lock()
	_errors.append("runtime error: %s (%s:%d in %s)" % [text, file.get_file(), line, function])
	_mutex.unlock()


## Returns the errors collected since the last call and clears them.
func take() -> PackedStringArray:
	_mutex.lock()
	var out: PackedStringArray = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return out
