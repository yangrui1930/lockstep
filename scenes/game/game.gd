extends Node2D
## The puzzle screen: keyboard input -> PuzzleSession (the rules) -> animated
## board and HUD. Moves never wait for animations: a new input finishes the
## running animation instantly, then applies.

signal level_won(moves: int, par: int)

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")
const PuzzleSession = preload("res://scripts/core/puzzle_session.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const BoardView = preload("res://scenes/game/board_view.gd")
const PieceView = preload("res://scenes/game/piece_view.gd")
const Palette = preload("res://scenes/game/palette.gd")

const MOVE_ACTIONS: Array[StringName] = [&"move_up", &"move_right", &"move_down", &"move_left"]
const HUD_TOP := 96.0
const HUD_BOTTOM := 64.0
const MAX_TILE := 72.0

@export var move_time: float = 0.11
@export var repeat_delay: float = 0.22
@export var repeat_interval: float = 0.09

## Global level index to play; -1 means Progress.current_level.
var level_index: int = -1
var level: Level
var session: PuzzleSession
var won: bool = false

var _board: BoardView
var _piece_a: PieceView
var _piece_b: PieceView
var _tweens: Array[Tween] = []
var _held: StringName = &""
var _held_time: float = 0.0
var _repeat_time: float = 0.0
var _tile: float = 64.0

var _title_label: Label
var _moves_label: Label
var _hint_label: Label
var _win_label: Label


func _ready() -> void:
	if level_index < 0:
		level_index = Progress.current_level
	level_index = clampi(level_index, 0, LevelLibrary.count() - 1)
	level = LevelLibrary.get_level(level_index)
	session = PuzzleSession.new(level)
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
	bg.add_child(bg_rect)

	_board = BoardView.new()
	add_child(_board)
	_piece_a = PieceView.new()
	_piece_b = PieceView.new()
	_board.add_child(_piece_a)
	_board.add_child(_piece_b)

	var hud := CanvasLayer.new()
	add_child(hud)
	_title_label = _make_label(hud, 30, Palette.TEXT)
	_title_label.position = Vector2(40, 28)
	_moves_label = _make_label(hud, 26, Palette.TEXT)
	_moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label = _make_label(hud, 18, Palette.TEXT_DIM)
	_hint_label.text = "Arrows / WASD: move both   ·   Z: undo   ·   R: restart"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label = _make_label(hud, 34, Palette.TEXT)
	_win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label.visible = false


func _make_label(parent: Node, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _layout() -> void:
	var view: Vector2 = get_viewport_rect().size
	var avail := Vector2(view.x - 80.0, view.y - HUD_TOP - HUD_BOTTOM)
	_tile = floorf(minf(MAX_TILE, minf(avail.x / level.width, avail.y / level.height)))
	var board_size := Vector2(level.width, level.height) * _tile
	_board.position = Vector2((view.x - board_size.x) * 0.5, HUD_TOP + (avail.y - board_size.y) * 0.5).floor()
	_board.setup(level, _tile)
	_piece_a.setup(Palette.PIECE_A, true, _tile)
	_piece_b.setup(Palette.PIECE_B, false, _tile)
	_moves_label.position = Vector2(view.x - 440.0, 30)
	_moves_label.size = Vector2(400, 40)
	_hint_label.position = Vector2(0, view.y - 44.0)
	_hint_label.size = Vector2(view.x, 30)
	_win_label.position = Vector2(0, view.y - 96.0)
	_win_label.size = Vector2(view.x, 44)
	_snap_views()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_echo():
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
	elif won and event.is_action_pressed(&"ui_accept"):
		_next_level()
		get_viewport().set_input_as_handled()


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
	match action:
		&"undo":
			if session.undo():
				won = false
				_refresh()
				_snap_views()
		&"restart":
			if session.restart():
				won = false
				_refresh()
				_snap_views()
		_:
			if won:
				return
			var dir: int = MOVE_ACTIONS.find(action)
			if dir < 0:
				return
			var r: Rules.StepResult = session.move(dir)
			_animate(r)
			_refresh()
			if r.changed() and r.won:
				_on_won()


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
	piece.position = _board.cell_center(session.a if piece == _piece_a else session.b)


func _animate(r: Rules.StepResult) -> void:
	_animate_piece(_piece_a, r.before_a, r.mid_a, r.dir, r.bumped_a or r.blocked_a)
	_animate_piece(_piece_b, r.before_b, r.mid_b, r.dir_b, r.bumped_b or r.blocked_b)
	_board.set_state(session.a, session.b)


func _animate_piece(piece: PieceView, before: int, mid: int, dir: int, stopped: bool) -> void:
	var from: Vector2 = _board.cell_center(before)
	piece.position = from
	var t := create_tween()
	_tweens.append(t)
	if stopped:
		var nudge: Vector2 = Vector2(Level.DIR_VECTORS[dir]) * _tile * 0.15
		t.tween_property(piece, "position", from + nudge, move_time * 0.4)
		t.tween_property(piece, "position", from, move_time * 0.6)
	else:
		t.tween_property(piece, "position", _board.cell_center(mid), move_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(_snap_piece.bind(piece))


func _refresh() -> void:
	_title_label.text = "%s   %s" % [level.id, level.title]
	var par_text: String = str(level.par) if level.par >= 0 else "?"
	_moves_label.text = "MOVES %d    BEST %s" % [session.moves, par_text]
	_win_label.visible = won
	if won:
		_win_label.text = "SOLVED in %d   ·   Enter: next level   ·   Z: undo" % session.moves


func _on_won() -> void:
	won = true
	_held = &""
	_refresh()
	level_won.emit(session.moves, level.par)


func _next_level() -> void:
	if level_index + 1 >= LevelLibrary.count():
		get_tree().change_scene_to_file("res://scenes/main/main.tscn")
		return
	Progress.current_level = level_index + 1
	get_tree().reload_current_scene()
