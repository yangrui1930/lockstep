extends SceneTree
## Smoke test: instantiate every scene under res://scenes, run it headless for a
## few physics frames, and fail on any engine or script error. Catches scenes that
## no longer load or crash on start, including ones the main scene never opens.
## Used by tools/check.sh. Direct use:
##   godot --headless --path . -s res://tests/smoke_scenes.gd
## Exit code: 0 if every scene ran cleanly, 1 otherwise.

const ErrorCatcher = preload("res://tests/error_catcher.gd")
const SCENE_ROOT := "res://scenes"
const FRAMES_PER_SCENE := 30


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var failed := 0
	var scenes: PackedStringArray = _find_scenes(SCENE_ROOT)
	for path in scenes:
		catcher.take()
		var errors: PackedStringArray = []
		var packed: PackedScene = load(path)
		if packed == null:
			errors.append("could not load scene")
		else:
			var instance: Node = packed.instantiate()
			root.add_child(instance)
			for _i in FRAMES_PER_SCENE:
				await physics_frame
			instance.queue_free()
			await process_frame
		errors.append_array(catcher.take())
		if errors.is_empty():
			print("  ok    %s" % path)
		else:
			failed += 1
			print("  FAIL  %s" % path)
			for error in errors:
				print("        %s" % error)
	OS.remove_logger(catcher)
	print("")
	print("%d scenes, %d failed" % [scenes.size(), failed])
	quit(0 if failed == 0 and not scenes.is_empty() else 1)


func _find_scenes(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for file_name in dir.get_files():
		if file_name.ends_with(".tscn"):
			found.append(dir_path.path_join(file_name))
	for sub in dir.get_directories():
		found.append_array(_find_scenes(dir_path.path_join(sub)))
	found.sort()
	return found
