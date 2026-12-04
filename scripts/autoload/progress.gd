extends Node
## Player progress and settings, saved to user://save.json, and which level is
## being played. Logic lives in scripts/core/save_data.gd.
## Command-line (after `--`): --unlock-all opens every level; --save-path=user://x.json
## uses another save file (handy for testing without touching the real one).

signal settings_changed

const CliArgs = preload("res://scripts/core/cli_args.gd")
const SaveData = preload("res://scripts/core/save_data.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")

const DEFAULT_SAVE_PATH := "user://save.json"

var data: SaveData
var current_level: int = 0
var save_path: String = DEFAULT_SAVE_PATH
## Tests set this to false so replays never write to the player's save.
var persist: bool = true
var unlock_all: bool = false


func _ready() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	save_path = args.get("save-path", DEFAULT_SAVE_PATH)
	unlock_all = args.has("unlock-all")
	data = SaveData.load_file(save_path)
	current_level = data.next_level(level_ids())
	apply_settings.call_deferred()


func level_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for lv in LevelLibrary.all():
		ids.append(lv.id)
	return ids


func is_unlocked(index: int) -> bool:
	return unlock_all or data.is_unlocked(index, level_ids())


## Records a win; returns true if it is a new best. Saves immediately.
func record_win(index: int, moves: int) -> bool:
	var improved: bool = data.record(LevelLibrary.get_level(index).id, moves)
	if improved:
		save()
	return improved


## Forgets every solved level (settings are kept).
func reset_progress() -> void:
	data.best.clear()
	current_level = 0
	save()


func save() -> void:
	if not persist:
		return
	var err: Error = data.save_file(save_path)
	if err != OK:
		push_warning("Progress: could not save to %s (%s)" % [save_path, error_string(err)])


func set_volume(which: String, value: float) -> void:
	match which:
		"master":
			data.master_volume = value
		"music":
			data.music_volume = value
		"sfx":
			data.sfx_volume = value
	apply_settings()
	save()


func set_fullscreen(on: bool) -> void:
	data.fullscreen = on
	apply_settings()
	save()


func apply_settings() -> void:
	Audio.set_volume(&"Master", data.master_volume)
	Audio.set_volume(&"Music", data.music_volume)
	Audio.set_volume(&"SFX", data.sfx_volume)
	if DisplayServer.get_name() != "headless":
		var want: Window.Mode = Window.MODE_FULLSCREEN if data.fullscreen else Window.MODE_WINDOWED
		if get_window().mode != want and not (want == Window.MODE_WINDOWED and get_window().mode == Window.MODE_MAXIMIZED):
			get_window().mode = want
	settings_changed.emit()
