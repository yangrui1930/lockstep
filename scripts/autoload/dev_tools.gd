extends Node
## Command-line hooks so agents and scripts can drive the game.
## Pass these after `--` (tools/run.sh and tools/screenshot.sh do that for you):
##   --scene=res://path/to/scene.tscn   start from this scene instead of the main scene
##   --level=1-3                        start playing this level (by id)
##   --screenshot=/abs/path.png         save one screenshot, then quit
##   --screenshot-delay=N               frames to wait before the screenshot (default 10)
## In debug builds, Esc quits from any scene unless that scene handles Esc itself
## (autoloads get _unhandled_input last, after the current scene).

const CliArgs = preload("res://scripts/core/cli_args.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const GAME_SCENE := "res://scenes/game/game.tscn"


func _ready() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	if args.has("scene"):
		_start_from_scene(args["scene"])
	elif args.has("level"):
		var index: int = LevelLibrary.index_of(args["level"])
		if index < 0:
			push_error("DevTools: no level with id '%s'" % args["level"])
			get_tree().quit(1)
			return
		Progress.current_level = index
		_start_from_scene(GAME_SCENE)
	if args.has("screenshot"):
		_screenshot_and_quit(args["screenshot"], int(args.get("screenshot-delay", "10")))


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
