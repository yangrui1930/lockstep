extends SceneTree
## End-to-end replay, run by tools/check.sh: for every level, take the solver's
## optimal solution, feed it to the real game scene as key presses, and require
## that the scene declares the level won, in exactly `par` moves.
## Run with --fixed-fps so animations take frames, not wall-clock time:
##   godot --headless --fixed-fps 60 --path . -s res://tests/replay_levels.gd [-- --filter=2-]

const CliArgs = preload("res://scripts/core/cli_args.gd")
const ErrorCatcher = preload("res://tests/error_catcher.gd")
const Level = preload("res://scripts/core/level.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Solver = preload("res://scripts/core/solver.gd")
## Loaded at run time, not preloaded: a preload here would compile game.gd while
## this script is parsed, before the autoloads (Progress) are registered.
const GAME_SCENE := "res://scenes/game/game.tscn"

const KEYS: Array[Key] = [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT]
## Frames to wait for one move's animation before giving up.
const MAX_FRAMES_PER_MOVE := 120


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = CliArgs.parse(OS.get_cmdline_user_args()).get("filter", "")
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	root.get_node("Progress").persist = false  # never write the player's save
	var failed := 0
	var ran := 0
	for i in LevelLibrary.count():
		var lv: Level = LevelLibrary.get_level(i)
		if not filter.is_empty() and not lv.id.begins_with(filter):
			continue
		ran += 1
		catcher.take()
		var problems: PackedStringArray = await _replay(i, lv)
		problems.append_array(catcher.take())
		if problems.is_empty():
			print("  ok    %-5s won in %d moves" % [lv.id, lv.par])
		else:
			failed += 1
			print("  FAIL  %s" % lv.id)
			for p in problems:
				print("        " + p)
	OS.remove_logger(catcher)
	root.get_node("Audio").stop_all()
	await process_frame
	await process_frame
	print("")
	print("%d levels replayed, %d failed" % [ran, failed])
	quit(0 if failed == 0 and ran > 0 else 1)


func _replay(index: int, lv: Level) -> PackedStringArray:
	var problems: PackedStringArray = []
	var sol := Solver.solve(lv)
	if not sol.solvable:
		problems.append("solver: unsolvable")
		return problems
	var game: Node = (load(GAME_SCENE) as PackedScene).instantiate()
	game.level_index = index
	var won_signals: Array[int] = []
	game.level_won.connect(func(moves: int, _par: int) -> void: won_signals.append(moves))
	root.add_child(game)
	await process_frame
	await process_frame
	for k in sol.path.size():
		if game.won:
			problems.append("won early, after %d of %d moves" % [k, sol.path.size()])
			break
		_send_key(KEYS[sol.path[k]], true)
		await process_frame
		_send_key(KEYS[sol.path[k]], false)
		await process_frame
		var frames := 0
		while game.is_animating() and frames < MAX_FRAMES_PER_MOVE:
			await process_frame
			frames += 1
		if frames >= MAX_FRAMES_PER_MOVE:
			problems.append("move %d: animation did not finish in %d frames" % [k + 1, MAX_FRAMES_PER_MOVE])
	if not game.won:
		problems.append("scene did not declare the level won after the solution %s" % Level.moves_to_string(sol.path))
	if won_signals.size() != 1:
		problems.append("level_won emitted %d times, expected once" % won_signals.size())
	if game.session.moves != lv.par:
		problems.append("scene counted %d moves, par is %d" % [game.session.moves, lv.par])
	game.queue_free()
	await process_frame
	return problems


func _send_key(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)
