extends Node
## Player progress and settings, saved to user://save.json, and which level is
## being played. Logic lives in scripts/core/save_data.gd.
## Command-line (after `--`): --unlock-all opens every level; --save-path=user://x.json
## uses another save file (handy for testing without touching the real one);
## --playlog-path=user://x.jsonl moves the local play log; --lang=en|zh overrides
## the language for this run.

signal settings_changed

const CliArgs = preload("res://scripts/core/cli_args.gd")
const SaveData = preload("res://scripts/core/save_data.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const I18n = preload("res://scripts/core/i18n.gd")

const DEFAULT_SAVE_PATH := "user://save.json"
const DEFAULT_PLAYLOG_PATH := "user://playlog.jsonl"

var data: SaveData
var current_level: int = 0
var save_path: String = DEFAULT_SAVE_PATH
var play_log_path: String = DEFAULT_PLAYLOG_PATH
## Tests set this to false so replays never write to the player's save.
var persist: bool = true
var unlock_all: bool = false


func _ready() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	save_path = args.get("save-path", DEFAULT_SAVE_PATH)
	play_log_path = args.get("playlog-path", DEFAULT_PLAYLOG_PATH)
	unlock_all = args.has("unlock-all")
	I18n.install()
	data = SaveData.load_file(save_path)
	_lang_override = args.get("lang", "")
	apply_language()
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
func record_win(index: int, moves: int, hinted: bool = false) -> bool:
	var id: String = LevelLibrary.get_level(index).id
	var had_clean: Variant = data.clean_best.get(id)
	var improved: bool = data.record(id, moves, hinted)
	if improved or had_clean != data.clean_best.get(id):
		save()
	return improved


## Appends one attempt (PlayLog.Attempt.to_dict) to the local play log, unless
## the player turned it off in settings or this is a test run.
func log_play(entry: Dictionary) -> void:
	if not persist or not data.record_play:
		return
	var f: FileAccess
	if FileAccess.file_exists(play_log_path):
		f = FileAccess.open(play_log_path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(play_log_path, FileAccess.WRITE)
	if f == null:
		push_warning("Progress: could not write play log %s (%s)" % [play_log_path, error_string(FileAccess.get_open_error())])
		return
	f.store_line(JSON.stringify(entry))
	f.close()


func set_record_play(on: bool) -> void:
	data.record_play = on
	save()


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


## --lang= for this run only; never written to the save.
var _lang_override: String = ""


## The language actually shown ("en" or "zh").
func language() -> String:
	var setting: String = _lang_override if _lang_override != "" else data.language
	return I18n.resolve(setting, OS.get_locale())


func apply_language() -> void:
	TranslationServer.set_locale(language())


func set_language(code: String) -> void:
	_lang_override = ""
	data.language = code
	apply_language()
	save()


## Android's back key (application/config/quit_on_go_back is off) acts like
## Esc: every screen already handles the pause action. The title screen quits.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var ev := InputEventAction.new()
		ev.action = &"pause"
		ev.pressed = true
		Input.parse_input_event(ev)
		var up := InputEventAction.new()
		up.action = &"pause"
		up.pressed = false
		Input.parse_input_event.call_deferred(up)


func set_fullscreen(on: bool) -> void:
	data.fullscreen = on
	apply_settings()
	save()


func apply_settings() -> void:
	Audio.set_volume(&"Master", data.master_volume)
	Audio.set_volume(&"Music", data.music_volume)
	Audio.set_volume(&"SFX", data.sfx_volume)
	# Phones run in immersive full screen (export option); switching to windowed
	# would bring the status bar back, and Settings hides the toggle there.
	if DisplayServer.get_name() != "headless" and not OS.has_feature("mobile"):
		var want: Window.Mode = Window.MODE_FULLSCREEN if data.fullscreen else Window.MODE_WINDOWED
		if get_window().mode != want and not (want == Window.MODE_WINDOWED and get_window().mode == Window.MODE_MAXIMIZED):
			get_window().mode = want
	settings_changed.emit()
