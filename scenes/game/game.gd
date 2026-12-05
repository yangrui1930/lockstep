extends Node2D
## The puzzle screen: keyboard input -> PuzzleSession (the rules) -> animated
## board, sounds and HUD. Moves never wait for animations: a new input finishes
## the running animation instantly, then applies. Undo and restart snap at once.

signal level_won(moves: int, par: int)

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")
const PuzzleSession = preload("res://scripts/core/puzzle_session.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const BoardView = preload("res://scenes/game/board_view.gd")
const PieceView = preload("res://scenes/game/piece_view.gd")
const Palette = preload("res://scenes/game/palette.gd")
const BACKGROUND_SHADER = preload("res://scenes/shared/background.gdshader")
const UI = preload("res://scripts/ui/ui.gd")
const Hint = preload("res://scripts/core/hint.gd")
const PlayLog = preload("res://scripts/core/play_log.gd")

const MOVE_ACTIONS: Array[StringName] = [&"move_up", &"move_right", &"move_down", &"move_left"]
const HUD_TOP := 104.0
const HUD_BOTTOM := 64.0
## Touch layout: room for the button bar under the board.
const HUD_BOTTOM_TOUCH := 150.0
const KEYS_HINT := "ARROWS / WASD  move both     Z  undo     R  restart     H  hint     ESC  pause"
const MAX_TILE := 76.0

@export_group("Timing (seconds)")
@export var move_time: float = 0.10
@export var land_time: float = 0.14
@export var fall_time: float = 0.16
@export var swap_time: float = 0.14
@export var repeat_delay: float = 0.22
@export var repeat_interval: float = 0.085
@export_group("Touch")
## Viewport pixels a finger must travel before a swipe counts as a move.
@export var swipe_distance: float = 36.0
@export_group("Juice")
## Squash on landing: scale along the move axis (the other axis gets the inverse).
@export var land_squash: float = 0.80
## How far a blocked piece nudges toward the obstacle, in tiles.
@export var bump_distance: float = 0.14
@export var shake_fall: float = 6.0
@export var shake_fail: float = 12.0
@export var shake_decay: float = 40.0

## Global level index to play; -1 means Progress.current_level.
var level_index: int = -1
## Set before adding the scene to play a level that is not in the library
## (tests do this); wins are then not recorded and there is no "next level".
var level: Level
var session: PuzzleSession
var won: bool = false

var _world: Node2D
var _board: BoardView
var _piece_a: PieceView
var _piece_b: PieceView
var _tweens: Array[Tween] = []
var _held: StringName = &""
var _held_time: float = 0.0
var _repeat_time: float = 0.0
var _tile: float = 64.0
var _board_origin: Vector2 = Vector2.ZERO
var _shake: float = 0.0
var _hint: Hint
## A hint was shown during this visit to the level: the win can't be "perfect".
var _hinted: bool = false
var _attempt: PlayLog.Attempt
var _hint_arrows: HintArrows
var _message_label: Label

var _title_label: Label
var _mirror_label: Label
var _moves_label: Label
var _hint_label: Label
var _win_panel: PanelContainer
var _win_title: Label
var _win_detail: Label
var _pause_layer: CanvasLayer
var _touch: bool = false
var _touch_bar: HBoxContainer
var _swipe_index: int = -1
var _swipe_start: Vector2 = Vector2.ZERO
var _swipe_done: bool = false
var _win_buttons: HBoxContainer
var _pause_resume: Button
## How far the bottom HUD is raised to clear the system's home-indicator strip.
var _lift: float = 0.0


## Pulsing chevrons on the pieces showing the hinted move (each piece's own
## direction, so the mirrored diamond's arrow points the other way).
class HintArrows:
	extends Node2D

	var tile: float = 64.0
	## [center, direction vector, color] per arrow.
	var arrows: Array = []
	var _time: float = 0.0

	func show_arrows(list: Array, p_tile: float) -> void:
		arrows = list
		tile = p_tile
		_time = 0.0
		visible = not list.is_empty()
		queue_redraw()

	func _process(delta: float) -> void:
		if visible:
			_time += delta
			queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.5 + 0.5 * sin(_time * 7.0)
		for arrow in arrows:
			var c: Vector2 = arrow[0]
			var v: Vector2 = arrow[1]
			var col: Color = arrow[2]
			var side := Vector2(-v.y, v.x)
			var tip: Vector2 = c + v * tile * (0.62 + 0.08 * pulse)
			var back: Vector2 = tip - v * tile * 0.2
			var pts := PackedVector2Array([back + side * tile * 0.18, tip, back - side * tile * 0.18])
			draw_polyline(pts, Color(col, 0.25), tile * 0.16, true)
			draw_polyline(pts, Color(col, 0.75 + 0.25 * pulse), tile * 0.06, true)


func _ready() -> void:
	if level == null:
		if level_index < 0:
			level_index = Progress.current_level
		level_index = clampi(level_index, 0, LevelLibrary.count() - 1)
		level = LevelLibrary.get_level(level_index)
	else:
		level_index = -1
	session = PuzzleSession.new(level)
	_hint = Hint.new(level)
	_touch = UI.touch_mode()
	Audio.play_music()
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()


func _build() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var bg_rect := ColorRect.new()
	bg_rect.color = Palette.BACKGROUND
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_material := ShaderMaterial.new()
	bg_material.shader = BACKGROUND_SHADER
	bg_rect.material = bg_material
	bg.add_child(bg_rect)

	_world = Node2D.new()
	add_child(_world)
	_board = BoardView.new()
	_world.add_child(_board)
	_piece_a = PieceView.new()
	_piece_b = PieceView.new()
	_board.add_child(_piece_a)
	_board.add_child(_piece_b)
	_hint_arrows = HintArrows.new()
	_hint_arrows.visible = false
	_board.add_child(_hint_arrows)

	var hud := CanvasLayer.new()
	add_child(hud)
	_title_label = _make_label(hud, 30, Palette.TEXT)
	_mirror_label = _make_label(hud, 18, Palette.PIECE_B)
	_mirror_label.text = tr("MIRROR  ·  the diamond moves left when you swipe right") if _touch else tr("MIRROR  ·  the diamond moves left when you press right")
	_mirror_label.visible = level.mirror
	_moves_label = _make_label(hud, 26, Palette.TEXT)
	_moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label = _make_label(hud, 17, Palette.TEXT_DIM)
	_hint_label.text = tr("SWIPE anywhere to move both pieces") if _touch else tr(KEYS_HINT)
	_message_label = _make_label(hud, 22, Palette.ACCENT)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_win_panel(hud)
	if _touch:
		_build_touch_bar(hud)
	_build_pause()


func _build_touch_bar(hud: CanvasLayer) -> void:
	_touch_bar = HBoxContainer.new()
	_touch_bar.name = "TouchBar"
	_touch_bar.theme = UI.theme()
	_touch_bar.add_theme_constant_override("separation", 16)
	hud.add_child(_touch_bar)
	var undo := _touch_button("Undo", tr("Undo"))
	# Held down, undo repeats like the Z key.
	undo.button_down.connect(_press.bind(&"undo"))
	undo.button_up.connect(_release.bind(&"undo"))
	_touch_button("Restart", tr("Restart")).pressed.connect(_do.bind(&"restart"))
	_touch_button("Hint", tr("Hint")).pressed.connect(_do.bind(&"hint"))
	_touch_button("Pause", tr("Pause")).pressed.connect(func() -> void:
		Audio.play("ui_select")
		_set_paused(true))


func _touch_button(node_name: String, text: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # a tap shouldn't leave a focus ring behind
	b.custom_minimum_size = Vector2(150, 64)
	b.add_theme_font_size_override("font_size", 24)
	_touch_bar.add_child(b)
	return b


func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.visible = false
	add_child(_pause_layer)
	var root := Control.new()
	root.theme = UI.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(300, 0)
	panel.add_child(box)
	var title: Label = UI.label(tr("PAUSED"), 36, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_pause_resume = UI.button(tr("Resume"), _set_paused.bind(false))
	box.add_child(_pause_resume)
	box.add_child(UI.button(tr("Restart level"), func() -> void:
		_set_paused(false)
		_do(&"restart")))
	box.add_child(UI.button(tr("Level select"), func() -> void: UI.go(self, UI.LEVELS)))
	box.add_child(UI.back_button(_exit_to_menu, tr("Main menu")))


func _set_paused(on: bool) -> void:
	_pause_layer.visible = on
	_held = &""
	if on:
		_finish_animations()
		_pause_resume.grab_focus()


func _build_win_panel(hud: CanvasLayer) -> void:
	_win_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.BACKGROUND, 0.92)
	style.border_color = Palette.ACCENT
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	_win_panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_win_panel.add_child(box)
	_win_title = _make_label(box, 36, Palette.ACCENT)
	_win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_detail = _make_label(box, 19, Palette.TEXT)
	_win_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _touch:
		_win_panel.theme = UI.theme()
		_win_buttons = HBoxContainer.new()
		_win_buttons.name = "WinButtons"
		_win_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		_win_buttons.add_theme_constant_override("separation", 14)
		box.add_child(_win_buttons)
		for item in [["Next", tr("Next level"), _next_level], ["Retry", tr("Try again"), _do.bind(&"restart")], ["Levels", tr("Level select"), func() -> void: UI.go(self, UI.LEVELS)]]:
			var b: Button = UI.button(item[1], item[2])
			b.name = item[0]
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(170, 60)
			_win_buttons.add_child(b)
	_win_panel.visible = false
	hud.add_child(_win_panel)


func _make_label(parent: Node, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _layout() -> void:
	var view: Vector2 = get_viewport_rect().size
	_lift = maxf(0.0, UI.safe_bottom(get_viewport()) + 6.0 - 20.0) if _touch else 0.0
	var avail := Vector2(view.x - 80.0, view.y - HUD_TOP - _hud_bottom())
	_tile = floorf(minf(MAX_TILE, minf(avail.x / level.width, avail.y / level.height)))
	var board_size := Vector2(level.width, level.height) * _tile
	_board_origin = Vector2((view.x - board_size.x) * 0.5, HUD_TOP + (avail.y - board_size.y) * 0.5).floor()
	_world.position = Vector2.ZERO
	_board.position = _board_origin
	_board.setup(level, _tile)
	_piece_a.setup(Palette.PIECE_A, true, _tile)
	_piece_b.setup(Palette.PIECE_B, false, _tile, level.mirror)
	_title_label.position = Vector2(40, 26)
	_mirror_label.position = Vector2(42, 66)
	_moves_label.position = Vector2(view.x - 760.0, 30)
	_moves_label.size = Vector2(720, 40)
	var bottom: float = view.y - (96.0 + _lift if _touch else 0.0)
	_message_label.position = Vector2(0, bottom - 80.0)
	_message_label.size = Vector2(view.x, 32)
	_hint_label.position = Vector2(0, bottom - 42.0)
	_hint_label.size = Vector2(view.x, 30)
	if _touch_bar != null:
		_touch_bar.reset_size()
		_touch_bar.position = Vector2((view.x - _touch_bar.size.x) * 0.5, view.y - _touch_bar.size.y - 20.0 - _lift).floor()
	_layout_win_panel()
	_snap_views()


func _hud_bottom() -> float:
	return HUD_BOTTOM_TOUCH + _lift if _touch else HUD_BOTTOM


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_echo():
		return
	if _pause_layer.visible:
		if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
			Audio.play("ui_back")
			_set_paused(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_on_touch(event)
		get_viewport().set_input_as_handled()
		return
	for action in MOVE_ACTIONS:
		if event.is_action_pressed(action):
			_press(action)
			return
		if event.is_action_released(action):
			_release(action)
			return
	if event.is_action_pressed(&"undo"):
		_press(&"undo")
	elif event.is_action_released(&"undo"):
		_release(&"undo")
	elif event.is_action_pressed(&"restart"):
		_do(&"restart")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"hint"):
		_do(&"hint")
		get_viewport().set_input_as_handled()
	elif won and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_next_level()
	elif event.is_action_pressed(&"pause"):
		if won:
			Audio.play("ui_back")
			UI.go(self, UI.LEVELS)
		else:
			Audio.play("ui_select")
			_set_paused(true)
		get_viewport().set_input_as_handled()


## A swipe anywhere off the buttons moves both pieces: one move per swipe,
## in the direction the finger travelled furthest.
func _on_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _swipe_index < 0:
			_swipe_index = event.index
			_swipe_start = event.position
			_swipe_done = false
		elif not event.pressed and event.index == _swipe_index:
			_swipe_index = -1
	elif event is InputEventScreenDrag and event.index == _swipe_index and not _swipe_done:
		var d: Vector2 = event.position - _swipe_start
		if d.length() >= swipe_distance:
			_swipe_done = true
			var dir: int
			if absf(d.x) > absf(d.y):
				dir = 1 if d.x > 0.0 else 3
			else:
				dir = 2 if d.y > 0.0 else 0
			_do(MOVE_ACTIONS[dir])


func _press(action: StringName) -> void:
	_held = action
	_held_time = 0.0
	_repeat_time = 0.0
	_do(action)
	get_viewport().set_input_as_handled()


func _release(action: StringName) -> void:
	if _held == action:
		_held = &""
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_update_shake(delta)
	if _held == &"":
		return
	_held_time += delta
	if _held_time < repeat_delay:
		return
	_repeat_time += delta
	while _repeat_time >= repeat_interval:
		_repeat_time -= repeat_interval
		_do(_held)


func _do(action: StringName) -> void:
	_finish_animations()
	_clear_hint()
	match action:
		&"undo":
			if session.undo():
				won = false
				_attempt_now().undos += 1
				Audio.play("undo")
				_after_jump()
		&"restart":
			if session.restart():
				won = false
				_attempt_now().restarts += 1
				Audio.play("restart")
				_flash_pieces()
				_after_jump()
		&"hint":
			_show_hint()
		_:
			if won:
				return
			var dir: int = MOVE_ACTIONS.find(action)
			if dir < 0:
				return
			var groups_before: int = Rules.pressed_groups(level, session.a, session.b)
			var doors_before: int = _open_door_count()
			var was_dead: bool = _hint.is_dead_end(session.a, session.b)
			var r: Rules.StepResult = session.move(dir)
			if r.changed():
				_attempt_now().steps += 1
				if not was_dead and _hint.is_dead_end(session.a, session.b):
					_attempt_now().dead_entries += 1
			_animate(r)
			_play_step_sounds(r, groups_before, doors_before)
			_refresh()
			if r.changed() and r.won:
				_on_won()


# ---------------------------------------------------------------- hints and play log

func _show_hint() -> void:
	if won:
		return
	var d: int = _hint.next_move(session.a, session.b)
	if d < 0:
		_message_label.text = tr("No way to win from here.   Z  undo     R  restart")
		_message_label.add_theme_color_override("font_color", Palette.PIT_RIM)
		Audio.play("bump")
		return
	_hinted = true
	_attempt_now().hints += 1
	var r: Rules.StepResult = Rules.step(level, session.a, session.b, d)
	var list: Array = []
	if not (r.bumped_a or r.blocked_a):
		list.append([_board.cell_center(session.a), Vector2(Level.DIR_VECTORS[r.dir]), Palette.PIECE_A])
	if not (r.bumped_b or r.blocked_b):
		list.append([_board.cell_center(session.b), Vector2(Level.DIR_VECTORS[r.dir_b]), Palette.PIECE_B])
	_hint_arrows.show_arrows(list, _tile)
	_message_label.text = tr("HINT   press %s") % [tr("UP"), tr("RIGHT"), tr("DOWN"), tr("LEFT")][d]
	_message_label.add_theme_color_override("font_color", Palette.ACCENT)
	Audio.play("ui_select")


func _clear_hint() -> void:
	if _hint_arrows != null:
		_hint_arrows.show_arrows([], _tile)
	if _message_label != null:
		_message_label.text = ""


## The attempt being recorded, started on first use (a new one after each win).
func _attempt_now() -> PlayLog.Attempt:
	if _attempt == null:
		_attempt = PlayLog.Attempt.new(level.id, level.par, Time.get_ticks_msec())
	return _attempt


func _log_attempt() -> void:
	if _attempt == null or level_index < 0:
		_attempt = null
		return
	Progress.log_play(_attempt.to_dict(Time.get_ticks_msec(), Time.get_unix_time_from_system()))
	_attempt = null


func _exit_tree() -> void:
	# Left the level (menu, level select, quit) without winning: log it as a quit.
	if _attempt != null and _attempt.steps > 0:
		_log_attempt()


func _after_jump() -> void:
	_refresh()
	_snap_views()
	_board.set_state(session.a, session.b, true)


# ---------------------------------------------------------------- animation

func is_animating() -> bool:
	for t in _tweens:
		if t.is_valid() and t.is_running():
			return true
	return false


func _finish_animations() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()
	_snap_views()


func _snap_views() -> void:
	_snap_piece(_piece_a)
	_snap_piece(_piece_b)
	_board.set_state(session.a, session.b)


func _snap_piece(piece: PieceView) -> void:
	piece.scale = Vector2.ONE
	piece.rotation = 0.0
	piece.modulate = Color.WHITE
	var cell: int = session.a if piece == _piece_a else session.b
	piece.position = _board.cell_center(cell)
	var goal: int = level.goal_a if piece == _piece_a else level.goal_b
	piece.lit = 1.0 if cell == goal else 0.0


func _animate(r: Rules.StepResult) -> void:
	_animate_piece(_piece_a, r, true)
	_animate_piece(_piece_b, r, false)
	_board.set_state(session.a, session.b)
	if r.invalid:
		_shake = shake_fail
	elif r.fell_a or r.fell_b:
		_shake = maxf(_shake, shake_fall)


func _animate_piece(piece: PieceView, r: Rules.StepResult, is_a: bool) -> void:
	var before: int = r.before_a if is_a else r.before_b
	var mid: int = r.mid_a if is_a else r.mid_b
	var dir: int = r.dir if is_a else r.dir_b
	var stopped: bool = (r.bumped_a or r.blocked_a) if is_a else (r.bumped_b or r.blocked_b)
	var fell: bool = r.fell_a if is_a else r.fell_b
	var from: Vector2 = _board.cell_center(before)
	var axis: Vector2 = Vector2(Level.DIR_VECTORS[dir])
	piece.position = from
	var t := create_tween()
	_tweens.append(t)
	if stopped:
		var nudge: Vector2 = axis * _tile * bump_distance
		t.tween_property(piece, "position", from + nudge, move_time * 0.4).set_ease(Tween.EASE_OUT)
		t.tween_property(piece, "position", from, move_time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if r.bumped_a if is_a else r.bumped_b:
			t.parallel().tween_callback(_spark.bind(from + axis * _tile * 0.5, piece.color, 4))
	else:
		t.tween_property(piece, "position", _board.cell_center(mid), move_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if fell:
			t.tween_property(piece, "scale", Vector2.ZERO, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(piece, "rotation", TAU * 0.6, fall_time)
			if r.invalid:
				t.tween_callback(_snap_piece.bind(piece))
				return
			var start: Vector2 = _board.cell_center(level.start_a if is_a else level.start_b)
			t.tween_callback(func() -> void:
				piece.position = start
				piece.rotation = 0.0
				_spark(start, piece.color, 10)
				Audio.play("respawn", -4.0))
			t.tween_property(piece, "scale", Vector2.ONE, fall_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif not r.swapped and not r.invalid:
			var squash := Vector2(land_squash, 1.0 / land_squash) if axis.x != 0.0 else Vector2(1.0 / land_squash, land_squash)
			t.tween_property(piece, "scale", squash, land_time * 0.3).set_ease(Tween.EASE_OUT)
			t.tween_property(piece, "scale", Vector2.ONE, land_time * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if r.invalid:
		t.tween_interval(fall_time)
		t.tween_callback(_snap_piece.bind(piece))
		return
	if r.swapped:
		var target: Vector2 = _board.cell_center(r.after_a if is_a else r.after_b)
		t.tween_property(piece, "scale", Vector2.ONE * 0.2, swap_time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			piece.position = target
			_spark(target, Palette.SWAP, 6))
		t.tween_property(piece, "scale", Vector2.ONE, swap_time * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(_snap_piece.bind(piece))


func _flash_pieces() -> void:
	for piece in [_piece_a, _piece_b]:
		var t := create_tween()
		_tweens.append(t)
		piece.scale = Vector2.ONE * 0.4
		t.tween_property(piece, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_shake(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(0.0, _shake - shake_decay * delta)
	_world.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake


## A small one-shot burst of particles at a board position.
func _spark(at: Vector2, color: Color, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.35
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = _tile * 0.8
	p.initial_velocity_max = _tile * 2.0
	p.damping_min = _tile * 2.0
	p.damping_max = _tile * 3.0
	p.scale_amount_min = _tile * 0.04
	p.scale_amount_max = _tile * 0.08
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	_board.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _celebrate() -> void:
	for goal in [level.goal_a, level.goal_b]:
		var at: Vector2 = _board.cell_center(goal)
		var p := CPUParticles2D.new()
		p.position = at
		p.amount = 48
		p.one_shot = true
		p.explosiveness = 0.9
		p.lifetime = 0.9
		p.spread = 180.0
		p.gravity = Vector2(0, _tile * 3.0)
		p.initial_velocity_min = _tile * 2.0
		p.initial_velocity_max = _tile * 5.0
		p.damping_min = _tile * 1.0
		p.damping_max = _tile * 2.0
		p.scale_amount_min = _tile * 0.05
		p.scale_amount_max = _tile * 0.11
		var colors := Gradient.new()
		colors.set_color(0, Palette.PIECE_A if goal == level.goal_a else Palette.PIECE_B)
		colors.set_color(1, Palette.ACCENT)
		p.color_initial_ramp = colors
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		p.color_ramp = fade
		_board.add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)
	for piece in [_piece_a, _piece_b]:
		var t := create_tween()
		_tweens.append(t)
		t.tween_property(piece, "scale", Vector2.ONE * 1.35, 0.12).set_ease(Tween.EASE_OUT)
		t.tween_property(piece, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- sound

func _open_door_count() -> int:
	var n := 0
	for d in level.doors:
		if session.is_door_open(d):
			n += 1
	return n


func _play_step_sounds(r: Rules.StepResult, groups_before: int, doors_before: int) -> void:
	if r.invalid:
		Audio.play("fail")
		return
	var moved_a: bool = r.mid_a != r.before_a
	var moved_b: bool = r.mid_b != r.before_b
	if moved_a or moved_b:
		Audio.play("move", 0.0, randf_range(0.96, 1.04))
	if (r.bumped_a or r.blocked_a or r.bumped_b or r.blocked_b):
		Audio.play("bump", -3.0 if (moved_a or moved_b) else 0.0)
	if r.fell_a or r.fell_b:
		Audio.play("fall")
	if r.swapped:
		Audio.play("swap")
	if Rules.pressed_groups(level, session.a, session.b) != groups_before:
		Audio.play("plate", -2.0)
	var doors_after: int = _open_door_count()
	if doors_after > doors_before:
		Audio.play("door_open")
	elif doors_after < doors_before:
		Audio.play("door_close")


# ---------------------------------------------------------------- HUD and flow

func _refresh() -> void:
	_title_label.text = "%s   %s" % [level.id, tr(level.title)]
	var par_text: String = str(level.par) if level.par >= 0 else "?"
	var text: String = tr("MOVES %d   /   PAR %s") % [session.moves, par_text]
	var record: Variant = Progress.data.best.get(level.id)
	if record != null:
		text += tr("   ·   YOUR BEST %d") % record
	_moves_label.text = text
	_moves_label.add_theme_color_override("font_color", Palette.TEXT if session.moves <= level.par else Palette.TEXT_DIM)
	_win_panel.visible = won
	if won:
		var keys: String = tr("ENTER  next level      R  try again      ESC  levels")
		if _hinted:
			_win_title.text = tr("SOLVED")
			_win_detail.text = tr("Solved with a hint. Solve it without one for the gold mark.")
		elif session.moves <= level.par:
			_win_title.text = tr("PERFECT")
			_win_detail.text = tr("Solved in %d moves, the best possible.") % session.moves
			keys = tr("ENTER  next level      Z  undo      ESC  levels")
		else:
			_win_title.text = tr("SOLVED")
			_win_detail.text = tr("%d moves. It can be done in %d.") % [session.moves, level.par]
		if not _touch:
			_win_detail.text += "\n" + keys
		_layout_win_panel()


func _layout_win_panel() -> void:
	var view: Vector2 = get_viewport_rect().size
	_win_panel.reset_size()
	_win_panel.position = Vector2((view.x - _win_panel.size.x) * 0.5, view.y - _hud_bottom() - _win_panel.size.y - 4.0).floor()


func _on_won() -> void:
	won = true
	_held = &""
	if level_index >= 0:
		Progress.record_win(level_index, session.moves, _hinted)
	var attempt: PlayLog.Attempt = _attempt_now()
	attempt.won = true
	attempt.final_moves = session.moves
	_log_attempt()
	Audio.play("win")
	_celebrate()
	_refresh()
	level_won.emit(session.moves, level.par)


func _next_level() -> void:
	if level_index < 0:
		_exit_to_menu()
		return
	if level_index + 1 >= LevelLibrary.count():
		UI.go(self, UI.CREDITS)  # finished the last level: roll the credits
		return
	Progress.current_level = level_index + 1
	get_tree().reload_current_scene.call_deferred()


func _exit_to_menu() -> void:
	UI.go(self, UI.TITLE)
