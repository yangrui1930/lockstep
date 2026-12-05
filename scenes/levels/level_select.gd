extends Control
## Level select: one row per world, eight buttons per row. A button shows the
## level id and a mark: hollow ring = solved, filled star dot = solved in par,
## dim and disabled = locked (unlock rule in scripts/core/save_data.gd).

const UI = preload("res://scripts/ui/ui.gd")
const Palette = preload("res://scenes/game/palette.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")

const WORLD_HINTS := [
	"walls stop only the piece that hits them",
	"a plate holds its door open",
	"the diamond's left and right are swapped",
	"a swap tile makes the pieces trade places",
	"a fallen piece starts over from its start",
]


class LevelButton:
	extends Button

	enum Mark { NONE, SOLVED, PERFECT }
	var mark: int = Mark.NONE

	func _draw() -> void:
		var c := Vector2(size.x - 13.0, 13.0)
		match mark:
			Mark.SOLVED:
				draw_arc(c, 5.0, 0.0, TAU, 20, Palette.PIECE_A, 2.0, true)
			Mark.PERFECT:
				draw_circle(c, 9.0, Color(Palette.ACCENT, 0.2))
				draw_circle(c, 5.5, Palette.ACCENT)


var _buttons: Array[Button] = []
var _status: Label
var _summary: String = ""


func _ready() -> void:
	var box: VBoxContainer = UI.screen(self, 10)
	var title: Label = UI.label(tr("LEVELS"), 44, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var ids: PackedStringArray = Progress.level_ids()
	var solved := 0
	var perfect := 0
	for w in LevelLibrary.WORLDS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(300, 0)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)
		info.add_child(UI.label("%d  %s" % [w + 1, tr(String(LevelLibrary.WORLDS[w]["name"])).to_upper()], 22, Palette.TEXT))
		var hint: Label = UI.label(tr(WORLD_HINTS[w]) if w < WORLD_HINTS.size() else "", 14, Palette.TEXT_DIM)
		info.add_child(hint)
		for index in LevelLibrary.indexes_in_world(w):
			var lv = LevelLibrary.get_level(index)
			var b := LevelButton.new()
			b.name = "Level_" + lv.id
			b.text = lv.id
			b.custom_minimum_size = Vector2(88, 64)
			b.add_theme_font_size_override("font_size", 22)
			b.tooltip_text = tr(lv.title)
			if Progress.data.is_perfect(lv.id, lv.par):
				b.mark = LevelButton.Mark.PERFECT
				perfect += 1
				solved += 1
			elif Progress.data.is_solved(lv.id):
				b.mark = LevelButton.Mark.SOLVED
				solved += 1
			b.disabled = not Progress.is_unlocked(index)
			b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
			b.pressed.connect(_on_level_pressed.bind(index))
			b.focus_entered.connect(_on_focus.bind(index))
			if not b.disabled:
				b.mouse_entered.connect(b.grab_focus)
			row.add_child(b)
			_buttons.append(b)

	var status: Label = UI.label("", 18, Palette.TEXT_DIM)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status)
	_status = status
	_summary = tr("solved %d / %d     in par %d / %d") % [solved, ids.size(), perfect, ids.size()]
	status.text = _summary

	var back: Button = UI.back_button(func() -> void: UI.go(self, UI.TITLE))
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)

	var start: int = clampi(Progress.current_level, 0, _buttons.size() - 1)
	if _buttons[start].disabled:
		start = 0
	_buttons[start].grab_focus.call_deferred()


func _on_focus(index: int) -> void:
	Audio.play("ui_move", -6.0)
	var lv = LevelLibrary.get_level(index)
	var best: Variant = Progress.data.best.get(lv.id)
	var detail: String = tr("par %d") % lv.par
	if best != null:
		detail += tr("   ·   your best %d") % best
	_status.text = "%s  %s     %s" % [lv.id, tr(lv.title), detail]


func _on_level_pressed(index: int) -> void:
	Audio.play("ui_select")
	Progress.current_level = index
	UI.go(self, UI.GAME)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		Audio.play("ui_back")
		UI.go(self, UI.TITLE)
		get_viewport().set_input_as_handled()
