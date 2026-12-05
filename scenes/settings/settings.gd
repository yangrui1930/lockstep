extends Control
## Settings: three volume sliders, fullscreen, reset progress. Every change is
## applied and saved at once (Progress autoload).

const UI = preload("res://scripts/ui/ui.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const Palette = preload("res://scenes/game/palette.gd")

const RESET_TEXT := "Reset progress"
const RESET_CONFIRM := "Press again to erase all progress"

## Set before reloading the screen after a language switch, so focus stays on it.
static var _focus_language: bool = false

var _reset: Button
var _first: Control


func _ready() -> void:
	var box: VBoxContainer = UI.screen(self, 18)
	var title: Label = UI.label(tr("SETTINGS"), 44, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 18)
	box.add_child(grid)
	_add_slider(grid, tr("Master volume"), "master", Progress.data.master_volume)
	_add_slider(grid, tr("Music"), "music", Progress.data.music_volume)
	_add_slider(grid, tr("Sound effects"), "sfx", Progress.data.sfx_volume)

	grid.add_child(UI.label(tr("Fullscreen"), 22))
	var fullscreen := CheckButton.new()
	fullscreen.name = "Fullscreen"
	fullscreen.button_pressed = Progress.data.fullscreen
	fullscreen.toggled.connect(func(on: bool) -> void:
		Audio.play("ui_select")
		Progress.set_fullscreen(on))
	grid.add_child(fullscreen)

	grid.add_child(UI.label(tr("Save play data\n(local file, for tuning levels)"), 18))
	var record := CheckButton.new()
	record.name = "RecordPlay"
	record.button_pressed = Progress.data.record_play
	record.tooltip_text = ProjectSettings.globalize_path(Progress.play_log_path)
	record.toggled.connect(func(on: bool) -> void:
		Audio.play("ui_select")
		Progress.set_record_play(on))
	grid.add_child(record)

	if not OS.has_feature("web"):
		grid.add_child(UI.label(tr("Language"), 22))
		var lang := Button.new()
		lang.name = "Language"
		lang.text = I18n.NAMES[Progress.language()]
		lang.custom_minimum_size = Vector2(140, 0)
		lang.size_flags_horizontal = Control.SIZE_SHRINK_END
		lang.pressed.connect(_on_language_pressed)
		lang.focus_entered.connect(func() -> void: Audio.play("ui_move", -6.0))
		grid.add_child(lang)
		if _focus_language:
			_first = lang

	_reset = Button.new()
	_reset.name = "Reset"
	_reset.text = tr(RESET_TEXT)
	_reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reset.pressed.connect(_on_reset_pressed)
	_reset.focus_exited.connect(func() -> void: _reset.text = tr(RESET_TEXT))
	box.add_child(_reset)

	var back: Button = UI.back_button(func() -> void: UI.go(self, UI.TITLE))
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	_first.grab_focus.call_deferred()


func _add_slider(grid: GridContainer, text: String, which: String, value: float) -> void:
	grid.add_child(UI.label(text, 22))
	var slider := HSlider.new()
	slider.name = "Volume_" + which
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(320, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v: float) -> void:
		Progress.set_volume(which, v)
		# Audible feedback at the new level (the effects bus for sfx/master).
		Audio.play("ui_move"))
	grid.add_child(slider)
	if _first == null:
		_first = slider


func _on_language_pressed() -> void:
	var codes: PackedStringArray = I18n.LANGUAGES
	var next: String = codes[(codes.find(Progress.language()) + 1) % codes.size()]
	Audio.play("ui_select")
	Progress.set_language(next)
	_focus_language = true
	UI.go(self, UI.SETTINGS)  # rebuild so every label is in the new language


func _on_reset_pressed() -> void:
	if _reset.text == tr(RESET_TEXT):
		Audio.play("ui_select")
		_reset.text = tr(RESET_CONFIRM)
		return
	Progress.reset_progress()
	Audio.play("fail")
	_reset.text = tr("Progress erased")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		Audio.play("ui_back")
		UI.go(self, UI.TITLE)
		get_viewport().set_input_as_handled()
