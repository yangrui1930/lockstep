extends SceneTree
## Feel checklist, proved in the real game scene (docs/design/feel-checklist.md).
## Run by tools/check.sh; --fixed-fps makes animations advance one frame per step:
##   godot --headless --fixed-fps 60 --path . -s res://tests/feel_checks.gd
##
## Each check builds a tiny level, sends key presses like a player would, and
## samples the pieces frame by frame: a move must tween (not teleport) and squash
## on landing, a blocked move must nudge, undo and restart must snap in the same
## frame, a win must emit particles, a fall or an invalid move must shake the
## screen, every action must ask Audio for a sound, and H must show a hint (or
## say "no way to win" in a dead end).

const ErrorCatcher = preload("res://tests/error_catcher.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Hint = preload("res://scripts/core/hint.gd")
const GAME_SCENE := "res://scenes/game/game.tscn"
const MAX_FRAMES := 120

const WALK := "#######\n#A...a#\n#B...b#\n#######"
const FALL := "######\n#Ax.a#\n#B..b#\n######"
const INVALID := "#####\n#BAx#\n#ab.#\n#####"
const SWAP := "#######\n#As..a#\n#B...b#\n#######"
const DOOR := "######\n#Ap.a#\n#B.Pb#\n######"

var _sounds: PackedStringArray = []
var _failures: PackedStringArray = []
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	root.get_node("Progress").persist = false
	TranslationServer.set_locale("en")  # the checks read English text
	root.get_node("Audio").played.connect(func(s: String) -> void: _sounds.append(s))

	await _check_walk()
	await _check_bump()
	await _check_undo_and_restart()
	await _check_win()
	await _check_fall()
	await _check_invalid()
	await _check_swap()
	await _check_door()
	await _check_hint()
	await _check_dead_end_hint()
	await _check_touch()

	for e in catcher.take():
		_fail("runtime error: " + e)
	OS.remove_logger(catcher)
	root.get_node("Audio").stop_all()
	await process_frame
	print("")
	print("%d feel checks, %d failed" % [_checks, _failures.size()])
	for f in _failures:
		print("  FAIL  " + f)
	quit(0 if _failures.is_empty() else 1)


# ------------------------------------------------------------------ checks

func _check_walk() -> void:
	var game: Node = await _open(WALK)
	var start: Vector2 = game._piece_a.position
	var target: Vector2 = game._board.cell_center(game.session.a + 1)
	var between := false
	var squashed := false
	_sounds.clear()
	await _press(KEY_RIGHT)
	var frames := 0
	while game.is_animating() and frames < MAX_FRAMES:
		var x: float = game._piece_a.position.x
		between = between or (x > start.x + 1.0 and x < target.x - 1.0)
		squashed = squashed or not game._piece_a.scale.is_equal_approx(Vector2.ONE)
		await process_frame
		frames += 1
	_expect(between, "move tweens: piece seen between cells")
	_expect(squashed, "landing bounce: piece scale changes while moving")
	_expect(game._piece_a.position.is_equal_approx(target), "move ends exactly on the target cell")
	_expect(_sounds.has("move"), "move plays a sound")
	await _close(game)


func _check_bump() -> void:
	var game: Node = await _open(WALK)
	var center: Vector2 = game._piece_a.position
	var nudged := false
	_sounds.clear()
	await _press(KEY_UP)
	var frames := 0
	while game.is_animating() and frames < MAX_FRAMES:
		nudged = nudged or not game._piece_a.position.is_equal_approx(center)
		await process_frame
		frames += 1
	_expect(nudged, "bump: blocked piece nudges toward the wall")
	_expect(game._piece_a.position.is_equal_approx(center), "bump: piece returns to its cell")
	_expect(game.session.moves == 0, "bump: a fully blocked move is not counted")
	_expect(_sounds.has("bump"), "bump plays a sound")
	await _close(game)


func _check_undo_and_restart() -> void:
	var game: Node = await _open(WALK)
	await _press(KEY_RIGHT)
	await _settle(game)
	await _press(KEY_RIGHT)  # undo must also cut a running animation short
	_sounds.clear()
	_send(KEY_Z, true)
	await process_frame
	_expect(game.session.moves == 1, "undo: one move taken back")
	_expect(not game.is_animating(), "undo: no animation runs after undo")
	_expect(game._piece_a.position.is_equal_approx(game._board.cell_center(game.session.a)), "undo: piece is on its cell in the same frame")
	_expect(_sounds.has("undo"), "undo plays a sound")
	_send(KEY_Z, false)
	await process_frame

	_sounds.clear()
	_send(KEY_R, true)
	await process_frame
	_expect(game.session.a == game.level.start_a, "restart: piece back at start")
	_expect(game._piece_a.position.is_equal_approx(game._board.cell_center(game.level.start_a)), "restart: piece snaps in the same frame")
	_expect(_sounds.has("restart"), "restart plays a sound")
	_send(KEY_R, false)
	await process_frame
	await _close(game)


func _check_win() -> void:
	var game: Node = await _open("par 4\n" + WALK)
	_sounds.clear()
	for k in 4:
		await _press(KEY_RIGHT)
		await _settle(game)
	_expect(game.won, "win: four moves right solve the walk level")
	_expect(game._win_title.text == "PERFECT", "win: four moves with par 4 and no hint is PERFECT")
	var particles := 0
	for c in game._board.get_children():
		if c is CPUParticles2D:
			particles += 1
	_expect(particles >= 2, "win: particles burst at both goals (found %d)" % particles)
	_expect(_sounds.has("win"), "win plays a sound")
	await _close(game)


func _check_fall() -> void:
	var game: Node = await _open(FALL)
	_sounds.clear()
	await _press(KEY_RIGHT)
	_expect(game._shake > 0.0, "fall: screen shakes")
	await _settle(game)
	_expect(game.session.a == game.level.start_a, "fall: piece is back at its start")
	_expect(_sounds.has("fall") and _sounds.has("respawn"), "fall and respawn play sounds (got %s)" % ",".join(_sounds))
	await _close(game)


func _check_invalid() -> void:
	var game: Node = await _open(INVALID)
	_sounds.clear()
	await _press(KEY_RIGHT)
	_expect(game._shake >= game.shake_fail * 0.5, "invalid move: strong screen shake")
	await _settle(game)
	_expect(game.session.moves == 0, "invalid move: not counted")
	_expect(_sounds.has("fail"), "invalid move plays the fail sound")
	await _close(game)


func _check_swap() -> void:
	var game: Node = await _open(SWAP)
	var a_start: int = game.session.a
	var b_start: int = game.session.b
	_sounds.clear()
	await _press(KEY_RIGHT)
	await _settle(game)
	_expect(game.session.b == a_start + 1 and game.session.a == b_start + 1, "swap: pieces traded places")
	_expect(_sounds.has("swap"), "swap plays a sound")
	await _close(game)


func _check_door() -> void:
	var game: Node = await _open(DOOR)
	_sounds.clear()
	await _press(KEY_RIGHT)
	await _settle(game)
	_expect(_sounds.has("plate") and _sounds.has("door_open"), "stepping on a plate plays plate + door_open (got %s)" % ",".join(_sounds))
	_sounds.clear()
	await _press(KEY_LEFT)
	await _settle(game)
	_expect(_sounds.has("door_close"), "leaving the plate plays door_close (got %s)" % ",".join(_sounds))
	await _close(game)


func _check_hint() -> void:
	var game: Node = await _open("par 4\n" + WALK)
	_send(KEY_H, true)
	await process_frame
	_send(KEY_H, false)
	_expect(game._hint_arrows.visible and game._hint_arrows.arrows.size() == 2, "hint: H shows an arrow on each piece")
	_expect(game._message_label.text.contains("RIGHT"), "hint: names the key to press (%s)" % game._message_label.text)
	await _press(KEY_RIGHT)
	_expect(not game._hint_arrows.visible and game._message_label.text == "", "hint: the next move clears it")
	for k in 3:
		await _settle(game)
		await _press(KEY_RIGHT)
	await _settle(game)
	_expect(game.won and game._win_title.text == "SOLVED", "hint: a hinted win in par is SOLVED, not PERFECT")
	await _close(game)


func _check_dead_end_hint() -> void:
	# 1-3 "Hold Up" has dead ends next to the start; find a move into one.
	var lv = LevelLibrary.get_level(LevelLibrary.index_of("1-3"))
	var hint := Hint.new(lv)
	var dead_dir := -1
	for d in 4:
		var r = Rules.step(lv, lv.start_a, lv.start_b, d)
		if r.changed() and hint.is_dead_end(r.after_a, r.after_b):
			dead_dir = d
			break
	_expect(dead_dir >= 0, "dead end: 1-3 has a losing first move")
	if dead_dir < 0:
		return
	var game: Node = (load(GAME_SCENE) as PackedScene).instantiate()
	game.level = lv
	root.add_child(game)
	await process_frame
	await process_frame
	await _press([KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT][dead_dir])
	await _settle(game)
	await _press(KEY_H)
	_expect(game._message_label.text.begins_with("No way to win"), "dead end: H says to undo or restart (%s)" % game._message_label.text)
	_expect(not game._hinted, "dead end: no hint was given, so the win can still be perfect")
	await _close(game)


func _check_touch() -> void:
	# Loaded at run time: ui.gd uses the Audio autoload, which a preload at the
	# top of a -s script would compile before autoloads exist (agent-mistakes).
	var ui: GDScript = load("res://scripts/ui/ui.gd")
	ui.force_touch = true
	var game: Node = await _open("par 4\n" + WALK)
	var bar: Node = game.find_child("TouchBar", true, false)
	_expect(bar != null and bar.visible, "touch: the button bar is shown")
	_expect(game._hint_label.text.begins_with("SWIPE"), "touch: the hint line says to swipe (%s)" % game._hint_label.text)
	await _swipe(Vector2(300, 300), Vector2(420, 310))
	await _settle(game)
	_expect(game.session.moves == 1 and game.session.a == game.level.start_a + 1, "touch: a right swipe moves both pieces right")
	await _swipe(Vector2(300, 300), Vector2(310, 305))
	await _settle(game)
	_expect(game.session.moves == 1, "touch: a short drag is not a move")
	(bar.get_node("Undo") as Button).button_down.emit()
	(bar.get_node("Undo") as Button).button_up.emit()
	_expect(game.session.moves == 0, "touch: the Undo button undoes")
	(bar.get_node("Hint") as Button).pressed.emit()
	_expect(game._hint_arrows.visible, "touch: the Hint button shows a hint")
	for k in 4:
		await _swipe(Vector2(300, 300), Vector2(300 + 80, 300))
		await _settle(game)
	_expect(game.won, "touch: four right swipes win the walk level")
	var buttons: Node = game.find_child("WinButtons", true, false)
	_expect(buttons != null and buttons.is_visible_in_tree(), "touch: the win panel has buttons")
	_expect(not game._win_detail.text.contains("ENTER"), "touch: the win panel shows no key hints")
	(buttons.get_node("Retry") as Button).pressed.emit()
	_expect(not game.won and game.session.moves == 0, "touch: Try again restarts the level")
	root.get_node("Progress").notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame
	_expect(game._pause_layer.visible, "Android back key: pauses the game")
	root.get_node("Progress").notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame
	_expect(not game._pause_layer.visible, "Android back key: a second press resumes")
	(bar.get_node("Pause") as Button).pressed.emit()
	_expect(game._pause_layer.visible, "touch: the Pause button pauses")
	await _close(game)
	ui.force_touch = false


# ------------------------------------------------------------------ helpers

## from/to are viewport coordinates. Input events arrive in window coordinates
## and are stretched into the viewport (20x in headless runs), so convert first.
func _swipe(from: Vector2, to: Vector2) -> void:
	var to_window: Transform2D = root.get_final_transform()
	from = to_window * from
	to = to_window * to
	var down := InputEventScreenTouch.new()
	down.position = from
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	for i in 4:
		var drag := InputEventScreenDrag.new()
		drag.position = from.lerp(to, (i + 1) / 4.0)
		drag.relative = (to - from) / 4.0
		Input.parse_input_event(drag)
		await process_frame
	var up := InputEventScreenTouch.new()
	up.position = to
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _open(map: String) -> Node:
	var parsed = LevelParser.parse("level t-1 Test\n" + map + "\n")
	var game: Node = (load(GAME_SCENE) as PackedScene).instantiate()
	game.level = parsed.levels[0]
	root.add_child(game)
	await process_frame
	await process_frame
	return game


func _close(game: Node) -> void:
	game.queue_free()
	await process_frame


## Press and release a key; returns right after the press has been handled.
func _press(key: Key) -> void:
	_send(key, true)
	await process_frame
	_send(key, false)


func _settle(game: Node) -> void:
	await process_frame
	var frames := 0
	while game.is_animating() and frames < MAX_FRAMES:
		await process_frame
		frames += 1


func _send(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("  ok    " + what)
	else:
		_failures.append(what)
		print("  FAIL  " + what)


func _fail(what: String) -> void:
	_checks += 1
	_failures.append(what)
