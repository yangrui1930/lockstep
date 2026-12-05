extends Node
## Command-line hooks so agents and scripts can drive the game.
## Pass these after `--` (tools/run.sh and tools/screenshot.sh do that for you):
##   --scene=res://path/to/scene.tscn   start from this scene instead of the main scene
##   --level=1-3                        start playing this level (by id)
##   --solve / --pause / --hint         with --level: play the solution / open the pause menu / show a hint
##   --verify-world=1                   play every level of world 1 through the game scene with the
##                                      solver's solution, print the result, quit (0 = all won).
##                                      For checking exported builds; on the web use ?verify-world=1
##   --screenshot=/abs/path.png         save one screenshot, then quit
##   --screenshot-delay=N               frames to wait before the screenshot (default 10)
##   --shoot-levels=/abs/dir            screenshot every level (or --only=2-) into dir, then quit
## In debug builds, Esc quits from any scene unless that scene handles Esc itself
## (autoloads get _unhandled_input last, after the current scene).

const CliArgs = preload("res://scripts/core/cli_args.gd")
const UI = preload("res://scripts/ui/ui.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Solver = preload("res://scripts/core/solver.gd")
const GAME_SCENE := "res://scenes/game/game.tscn"


func _ready() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		args.merge(_web_query_args())
	if args.has("touch"):
		UI.force_touch = true
	if args.has("verify-world"):
		_verify_world.call_deferred(int(args["verify-world"]))
		return
	if args.has("scene"):
		_start_from_scene(args["scene"])
	elif args.has("level"):
		var index: int = LevelLibrary.index_of(args["level"])
		if index < 0:
			push_error("DevTools: no level with id '%s'" % args["level"])
			get_tree().quit(1)
			return
		# Deferred: the Progress autoload's _ready runs after ours and would
		# overwrite current_level with the save's "continue" level.
		(func() -> void: Progress.current_level = index).call_deferred()
		_start_from_scene(GAME_SCENE)
	if args.has("solve") or args.has("pause") or args.has("hint"):
		_drive_game(args.has("solve"), args.has("pause"), args.has("hint"))
	if args.has("screenshot"):
		_screenshot_and_quit(args["screenshot"], int(args.get("screenshot-delay", "10")))
	elif args.has("shoot-levels"):
		_shoot_levels(args["shoot-levels"], args.get("only", ""), int(args.get("screenshot-delay", "20")))


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("ui_cancel"):
		get_tree().quit()


func _start_from_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("DevTools: scene not found: %s" % path)
		get_tree().quit(1)
		return
	get_tree().change_scene_to_file.call_deferred(path)


func _screenshot_and_quit(path: String, delay_frames: int) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("DevTools: --screenshot needs a window; run without --headless")
		get_tree().quit(1)
		return
	for _i in delay_frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(path)
	if err != OK:
		push_error("DevTools: could not save screenshot to %s (%s)" % [path, error_string(err)])
		get_tree().quit(1)
		return
	print("DevTools: screenshot saved to %s" % path)
	get_tree().quit()


func _shoot_levels(dir: String, only: String, delay_frames: int) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("DevTools: --shoot-levels needs a window; run without --headless")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame  # the root is still adding autoloads during _ready
	for i in LevelLibrary.count():
		var id: String = LevelLibrary.get_level(i).id
		if not only.is_empty() and not id.begins_with(only):
			continue
		Progress.current_level = i
		get_tree().change_scene_to_file(GAME_SCENE)
		for _f in delay_frames:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = dir.path_join("%s.png" % id)
		get_viewport().get_texture().get_image().save_png(path)
		print(path)
	get_tree().quit()


## --solve plays the level's optimal solution (to look at the win screen);
## --pause opens the pause overlay.
func _drive_game(solve: bool, pause: bool, hint: bool = false) -> void:
	for i in 3:
		await get_tree().process_frame
	var game: Node = get_tree().current_scene
	if game == null or not game.has_method("is_animating"):
		push_error("DevTools: --solve/--pause need the game scene (use --level=<id>)")
		return
	if solve:
		Progress.persist = false  # a scripted win must not land in the player's save
		for d in Solver.solve(game.level).path:
			game._do(game.MOVE_ACTIONS[d])
	if hint:
		game._do(&"hint")
	if pause:
		game._set_paused(true)


## Web builds have no command line; read ?key=value pairs from the page URL instead.
func _web_query_args() -> Dictionary:
	var out: Dictionary = {}
	var query: Variant = JavaScriptBridge.eval("window.location.search", true)
	if typeof(query) != TYPE_STRING:
		return out
	for pair in String(query).trim_prefix("?").split("&", false):
		var kv: PackedStringArray = pair.split("=", true, 1)
		out[kv[0].uri_decode()] = kv[1].uri_decode() if kv.size() > 1 else ""
	return out


func _verify_world(world: int) -> void:
	Progress.persist = false
	await get_tree().process_frame
	var ok := 0
	var indexes: PackedInt32Array = LevelLibrary.indexes_in_world(world - 1)
	for index in indexes:
		Progress.current_level = index
		get_tree().change_scene_to_file(GAME_SCENE)
		for i in 3:
			await get_tree().process_frame
		var game: Node = get_tree().current_scene
		var lv = LevelLibrary.get_level(index)
		for d in Solver.solve(lv).path:
			game._do(game.MOVE_ACTIONS[d])
			await get_tree().process_frame
		var won: bool = game.won and game.session.moves == lv.par
		ok += 1 if won else 0
		print("VERIFY %s %s in %d moves" % [lv.id, "won" if won else "FAILED", game.session.moves])
	var passed: bool = indexes.size() > 0 and ok == indexes.size()
	print("VERIFY RESULT world %d: %d/%d %s" % [world, ok, indexes.size(), "PASS" if passed else "FAIL"])
	if not OS.has_feature("web"):
		get_tree().quit(0 if passed else 1)
