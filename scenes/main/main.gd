extends Control
## Title screen: the name, two pieces stepping in lockstep, and the main menu.

const UI = preload("res://scripts/ui/ui.gd")
const Palette = preload("res://scenes/game/palette.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")


## Two pieces walking side by side; the diamond bumps into a little wall while
## the circle keeps going, which is the whole game in one picture.
class TitleArt:
	extends Control

	const STEP_TIME := 0.42
	var _time: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(520, 120)

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var cell: float = 44.0
		var cols: int = 9
		var origin := Vector2((size.x - cols * cell) * 0.5, 10.0)
		for row in 2:
			for col in cols:
				var r := Rect2(origin + Vector2(col, row) * cell, Vector2(cell, cell)).grow(-2.0)
				draw_rect(r, Color(Palette.FLOOR, 0.9))
				draw_rect(r, Palette.FLOOR_EDGE, false, 1.0)
		# A wall stub in the bottom row stops the diamond at column 4.
		var wall_x: float = origin.x + 5 * cell
		draw_line(Vector2(wall_x, origin.y + cell), Vector2(wall_x, origin.y + 2 * cell), Palette.WALL_LINE, 3.0)
		var cycle: float = fmod(_time / STEP_TIME, 10.0)
		var step: int = int(cycle)
		var t: float = ease(clampf((cycle - step) * 2.2, 0.0, 1.0), -2.0)
		var a_col: float = minf(step + t, 8.0) if step < 8 else 8.0
		var b_col: float = minf(a_col, 4.0)
		var bump: float = 0.0
		if step >= 4 and step < 8:
			bump = sin(clampf((cycle - step) * 2.2, 0.0, 1.0) * PI) * 0.12
		var ca := origin + Vector2(a_col + 0.5, 0.5) * cell
		var cb := origin + Vector2(b_col + 0.5 + bump, 1.5) * cell
		draw_circle(ca, cell * 0.42, Color(Palette.PIECE_A, 0.15))
		draw_circle(ca, cell * 0.28, Palette.PIECE_A)
		var d: float = cell * 0.32
		var diamond := PackedVector2Array([cb + Vector2(0, -d), cb + Vector2(d, 0), cb + Vector2(0, d), cb + Vector2(-d, 0)])
		draw_circle(cb, cell * 0.42, Color(Palette.PIECE_B, 0.15))
		draw_colored_polygon(diamond, Palette.PIECE_B)


func _ready() -> void:
	var box: VBoxContainer = UI.screen(self, 12)
	var title: Label = UI.label(tr("TANDEM STEPS"), 88, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(Palette.WALL_LINE, 0.35))
	box.add_child(title)
	var tag_text: String = tr("one swipe  ·  two pieces  ·  both must reach home") if UI.touch_mode() else tr("one set of arrow keys  ·  two pieces  ·  both must reach home")
	var tagline: Label = UI.label(tag_text, 20, Palette.TEXT_DIM)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tagline)
	box.add_child(TitleArt.new())

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.custom_minimum_size = Vector2(320, 0)
	box.add_child(buttons)
	var solved: int = Progress.data.best.size()
	var play_text: String = tr("Play") if solved == 0 else tr("Continue   %s") % LevelLibrary.get_level(Progress.current_level).id
	var play: Button = UI.button(play_text, _on_play)
	play.name = "Play"
	buttons.add_child(play)
	for item in [["Levels", tr("Levels"), UI.LEVELS], ["Settings", tr("Settings"), UI.SETTINGS], ["Credits", tr("Credits"), UI.CREDITS]]:
		var path: String = item[2]
		var b: Button = UI.button(item[1], func() -> void: UI.go(self, path))
		b.name = item[0]
		buttons.add_child(b)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var quit: Button = UI.back_button(func() -> void: get_tree().quit(), tr("Quit"))
		quit.name = "Quit"
		buttons.add_child(quit)

	var footer: Label = UI.label(tr("Design, code, levels, art and sound: all made by an AI agent."), 16, Color(Palette.TEXT_DIM, 0.8))
	footer.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	footer.position.y -= 40
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(footer)
	Audio.play_music()
	play.grab_focus.call_deferred()


func _notification(what: int) -> void:
	# Android back key on the title screen leaves the game.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _on_play() -> void:
	UI.go(self, UI.GAME)
