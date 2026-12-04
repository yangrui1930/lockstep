extends SceneTree
## Minimal headless test runner (why: docs/decisions/0002-minimal-test-runner.md).
## Use tools/test.sh, which also refreshes the class cache and fails on SCRIPT ERROR
## output. Direct use:
##   godot --headless --path . -s res://tests/run_tests.gd -- --filter=cooldown
## Exit code: 0 if at least one test ran and none failed, 1 otherwise.

const CliArgs = preload("res://scripts/core/cli_args.gd")
const ErrorCatcher = preload("res://tests/error_catcher.gd")
const TEST_ROOT := "res://tests/unit"


func _initialize() -> void:
	var filter: String = CliArgs.parse(OS.get_cmdline_user_args()).get("filter", "")
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var passed := 0
	var failed := 0
	for path in _find_test_files(TEST_ROOT):
		if not filter.is_empty() and not path.get_file().contains(filter):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("  FAIL  %s: could not load (parse error?)" % path)
			failed += 1
			continue
		for test_name in _test_methods(script):
			catcher.take()
			var test: Object = script.new()
			test.call("before_each")
			test.call(test_name)
			test.call("after_each")
			var failures: PackedStringArray = test.get("failures")
			failures.append_array(catcher.take())
			if failures.is_empty():
				passed += 1
				print("  ok    %s::%s" % [path.get_file(), test_name])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [path.get_file(), test_name])
				for failure in failures:
					print("        %s" % failure)
	OS.remove_logger(catcher)
	print("")
	if passed + failed == 0:
		print("No tests ran (filter: '%s')." % filter)
		quit(1)
		return
	print("%d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _find_test_files(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for file_name in dir.get_files():
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			found.append(dir_path.path_join(file_name))
	for sub in dir.get_directories():
		found.append_array(_find_test_files(dir_path.path_join(sub)))
	found.sort()
	return found


func _test_methods(script: GDScript) -> PackedStringArray:
	var names: PackedStringArray = []
	for method in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not names.has(method_name):
			names.append(method_name)
	return names
