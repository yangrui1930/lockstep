extends SceneTree
## Menu flow and save round trip through the real screens, run by tools/check.sh:
##   godot --headless --fixed-fps 60 --path . -s res://tests/menu_flow.gd
## Uses its own save file (user://test_menu_flow.json), never the player's.
##
## Title -> Levels -> 1-1 (locked levels really are disabled) -> solve 1-1 in the
## game -> the save file on disk has the record -> level select shows it and opens
## 1-2 and 1-3 -> settings change a volume (saved) and reset progress -> credits
## show the Godot license.

const ErrorCatcher = preload("res://tests/error_catcher.gd")
const SaveData = preload("res://scripts/core/save_data.gd")
const Solver = preload("res://scripts/core/solver.gd")
const TEST_SAVE := "user://test_menu_flow.json"
const TEST_LOG := "user://test_menu_flow_playlog.jsonl"
const PlayLog = preload("res://scripts/core/play_log.gd")

var _failures: PackedStringArray = []
var _checks: int = 0
var _progress: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	_progress = root.get_node("Progress")
	_remove_save()
	_progress.save_path = TEST_SAVE
	_progress.play_log_path = TEST_LOG
	_progress.persist = true
	_progress.data = SaveData.new()
	_progress.current_level = 0
	_progress.unlock_all = false
	_progress.set_language("en")  # the checks read English text

	var title: Node = await _open("res://scenes/main/main.tscn")
	_expect(_find(title, "Play").text == "Play", "title: fresh save shows Play, not Continue")
	_find(title, "Levels").pressed.emit()
	var levels: Node = await _wait_for("LevelSelect")
	_expect(levels != null, "title -> Levels opens the level select")
	if levels != null:
		_expect(not _find(levels, "Level_1-1").disabled, "level select: 1-1 is open")
		_expect(_find(levels, "Level_1-2").disabled, "level select: 1-2 is locked on a fresh save")
		_find(levels, "Level_1-1").pressed.emit()
	var game: Node = await _wait_for("Game")
	_expect(game != null and game.level.id == "1-1", "level select -> 1-1 starts the game on 1-1")
	if game != null:
		for d in Solver.solve(game.level).path:
			game._do(game.MOVE_ACTIONS[d])
		_expect(game.won, "game: the optimal solution wins 1-1")
		var on_disk: RefCounted = SaveData.load_file(TEST_SAVE)
		_expect(on_disk.best.get("1-1") == game.level.par, "save file on disk records 1-1 = par (%s)" % str(on_disk.best))
		var log: Array[Dictionary] = PlayLog.parse_lines(FileAccess.get_file_as_string(TEST_LOG))
		_expect(log.size() == 1 and log[0]["id"] == "1-1" and log[0]["won"] and int(log[0]["steps"]) == game.level.par, "play log: one line for the 1-1 win (%s)" % str(log))
		game._unhandled_input(_action_event(&"ui_accept"))
		await _wait_frames(5)
		_expect(current_scene.level.id == "1-2", "ENTER after a win goes to 1-2")
		current_scene._do(&"move_right")
		await _wait_frames(2)

	levels = await _open("res://scenes/levels/level_select.tscn")
	var log2: Array[Dictionary] = PlayLog.parse_lines(FileAccess.get_file_as_string(TEST_LOG))
	_expect(log2.size() == 2 and log2[1]["id"] == "1-2" and not log2[1]["won"], "play log: leaving 1-2 unsolved logs a quit")
	_expect(_find(levels, "Level_1-1").mark == 2, "level select: 1-1 marked as solved in par")
	_expect(not _find(levels, "Level_1-2").disabled and not _find(levels, "Level_1-3").disabled, "solving 1-1 opens 1-2 and 1-3 (skip one)")
	_expect(_find(levels, "Level_1-4").disabled, "1-4 stays locked")

	title = await _open("res://scenes/main/main.tscn")
	_expect(_find(title, "Play").text.begins_with("Continue"), "title: Continue once a level is solved")

	var settings: Node = await _open("res://scenes/settings/settings.tscn")
	(_find(settings, "Volume_music") as HSlider).value = 0.3
	_expect(is_equal_approx(SaveData.load_file(TEST_SAVE).music_volume, 0.3), "settings: music volume saved to disk")
	var record: CheckButton = _find(settings, "RecordPlay")
	_expect(record.button_pressed, "settings: play log is on by default")
	record.button_pressed = false
	_expect(not SaveData.load_file(TEST_SAVE).record_play, "settings: turning the play log off is saved")
	var reset: Button = _find(settings, "Reset")
	reset.pressed.emit()
	_expect(_progress.data.best.size() == 1, "settings: first Reset press only asks to confirm")
	reset.pressed.emit()
	_expect(_progress.data.best.is_empty() and SaveData.load_file(TEST_SAVE).best.is_empty(), "settings: second press erases progress on disk")
	_expect(is_equal_approx(SaveData.load_file(TEST_SAVE).music_volume, 0.3), "settings: reset keeps the settings")

	_find(settings, "Language").pressed.emit()
	settings = await _wait_for("Settings")
	await _wait_frames(2)
	_expect(SaveData.load_file(TEST_SAVE).language == "zh", "settings: switching language is saved")
	_expect(settings != null and _find(settings, "Language").text == "中文" and _find(settings, "Reset").text == "清除进度", "settings: the screen reloads in Chinese")
	title = await _open("res://scenes/main/main.tscn")
	_expect(_find(title, "Levels").text == "选关", "title: menu is in Chinese after the switch")
	_progress.set_language("en")

	var credits: Node = await _open("res://scenes/credits/credits.tscn")
	_expect((_find(credits, "License") as Label).text.contains("Godot"), "credits: Godot license text shown")

	for e in catcher.take():
		_failures.append("runtime error: " + e)
		_checks += 1
	OS.remove_logger(catcher)
	_remove_save()
	root.get_node("Audio").stop_all()
	current_scene.queue_free()
	await process_frame
	print("")
	print("%d menu checks, %d failed" % [_checks, _failures.size()])
	for f in _failures:
		print("  FAIL  " + f)
	quit(0 if _failures.is_empty() else 1)


func _open(path: String) -> Node:
	change_scene_to_file(path)
	await _wait_frames(4)
	return current_scene


func _wait_for(scene_name: String) -> Node:
	for i in 30:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			await process_frame
			return current_scene
	return null


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _find(node: Node, node_name: String) -> Node:
	var found: Node = node.find_child(node_name, true, false)
	if found == null:
		_failures.append("no node named %s in %s" % [node_name, node.name])
		return Button.new()
	return found


func _action_event(action: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev


func _remove_save() -> void:
	for p in [TEST_SAVE, TEST_SAVE + ".tmp", TEST_LOG]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("  ok    " + what)
	else:
		_failures.append(what)
		print("  FAIL  " + what)
