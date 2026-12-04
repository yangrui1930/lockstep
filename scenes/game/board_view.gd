extends Node2D
## Draws the static board in the neon style: floor tiles, glowing wall outlines,
## goals, start markers, plates, doors, pits and swap tiles. Pieces are separate
## nodes (piece_view.gd). Local origin = top-left corner of cell (0, 0).
## Doors and plates animate between states; set_state(..., true) snaps them.

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Palette = preload("res://scenes/game/palette.gd")

## How fast doors/plates move between states (1 / seconds).
const STATE_SPEED := 14.0

var level: Level
var tile: float = 64.0
var a: int = -1
var b: int = -1
var _time: float = 0.0
## Per door / plate: 0 = closed / up, 1 = open / pressed, animated toward the target.
var _door_amount: PackedFloat32Array = PackedFloat32Array()
var _plate_amount: PackedFloat32Array = PackedFloat32Array()
## Goal "lit" amount when the right piece stands on it.
var _goal_amount: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


func setup(p_level: Level, p_tile: float) -> void:
	level = p_level
	tile = p_tile
	_door_amount.resize(level.doors.size())
	_plate_amount.resize(level.plates.size())
	queue_redraw()


func set_state(p_a: int, p_b: int, instant: bool = false) -> void:
	a = p_a
	b = p_b
	if instant:
		for k in level.doors.size():
			_door_amount[k] = _door_target(k)
		for k in level.plates.size():
			_plate_amount[k] = _plate_target(k)
		_goal_amount[0] = 1.0 if a == level.goal_a else 0.0
		_goal_amount[1] = 1.0 if b == level.goal_b else 0.0
	queue_redraw()


func cell_center(index: int) -> Vector2:
	var p: Vector2i = level.pos_of(index)
	return Vector2((p.x + 0.5) * tile, (p.y + 0.5) * tile)


func _door_target(k: int) -> float:
	return 1.0 if Rules.is_door_open(level, level.doors[k], a, b) else 0.0


func _plate_target(k: int) -> float:
	var p: int = level.plates[k]
	return 1.0 if p == a or p == b else 0.0


func _process(delta: float) -> void:
	if level == null:
		return
	_time += delta
	var step: float = STATE_SPEED * delta
	for k in level.doors.size():
		_door_amount[k] = move_toward(_door_amount[k], _door_target(k), step)
	for k in level.plates.size():
		_plate_amount[k] = move_toward(_plate_amount[k], _plate_target(k), step)
	_goal_amount[0] = move_toward(_goal_amount[0], 1.0 if a == level.goal_a else 0.0, step * 0.7)
	_goal_amount[1] = move_toward(_goal_amount[1], 1.0 if b == level.goal_b else 0.0, step * 0.7)
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var w: float = maxf(2.0, tile * 0.045)
	for i in level.cell_count():
		var t: int = level.tiles[i]
		if t == Level.Tile.VOID or t == Level.Tile.WALL:
			continue
		var rect := _cell_rect(i)
		draw_rect(rect.grow(-tile * 0.03), Palette.FLOOR)
		draw_rect(rect.grow(-tile * 0.03), Palette.FLOOR_EDGE, false, 1.0)
	_draw_walls(w)
	for k in level.plates.size():
		_draw_plate(level.plates[k], _plate_amount[k], w)
	_draw_marker(level.start_a, Palette.PIECE_A, true, 0.22, w * 0.6, true)
	_draw_marker(level.start_b, Palette.PIECE_B, false, 0.22, w * 0.6, true)
	for i in level.cell_count():
		match level.tiles[i]:
			Level.Tile.PIT:
				_draw_pit(i, w)
			Level.Tile.SWAP:
				_draw_swap(i, w)
	_draw_goal(level.goal_a, Palette.PIECE_A, true, _goal_amount[0], w)
	_draw_goal(level.goal_b, Palette.PIECE_B, false, _goal_amount[1], w)
	for k in level.doors.size():
		_draw_door(level.doors[k], _door_amount[k], w)


func _cell_rect(i: int) -> Rect2:
	var p: Vector2i = level.pos_of(i)
	return Rect2(p.x * tile, p.y * tile, tile, tile)


func _is_wall(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= level.width or y >= level.height:
		return false
	return level.tiles[y * level.width + x] == Level.Tile.WALL


## Walls: dark fill plus a neon outline along every wall edge that faces the
## playfield (floor-like cells). Edges facing the outside or void stay dark, so
## the outer frame reads as the rim of the floor instead of a heavy slab.
func _draw_walls(w: float) -> void:
	var segments := PackedVector2Array()
	for i in level.cell_count():
		if level.tiles[i] != Level.Tile.WALL:
			continue
		var p: Vector2i = level.pos_of(i)
		var r := _cell_rect(i)
		draw_rect(r, Palette.WALL_FILL)
		var inset: float = w * 0.5
		if _is_open(p.x, p.y - 1):
			segments.append_array([Vector2(r.position.x - inset, r.position.y + inset), Vector2(r.end.x + inset, r.position.y + inset)])
		if _is_open(p.x, p.y + 1):
			segments.append_array([Vector2(r.position.x - inset, r.end.y - inset), Vector2(r.end.x + inset, r.end.y - inset)])
		if _is_open(p.x - 1, p.y):
			segments.append_array([Vector2(r.position.x + inset, r.position.y - inset), Vector2(r.position.x + inset, r.end.y + inset)])
		if _is_open(p.x + 1, p.y):
			segments.append_array([Vector2(r.end.x - inset, r.position.y - inset), Vector2(r.end.x - inset, r.end.y + inset)])
	if segments.is_empty():
		return
	draw_multiline(segments, Color(Palette.WALL_LINE, 0.10), w * 5.0)
	draw_multiline(segments, Color(Palette.WALL_LINE, 0.25), w * 2.4)
	draw_multiline(segments, Palette.WALL_LINE, w)


## True for in-board cells a piece could stand on (not wall, not void).
func _is_open(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= level.width or y >= level.height:
		return false
	var t: int = level.tiles[y * level.width + x]
	return t != Level.Tile.WALL and t != Level.Tile.VOID


func _glow_arc(c: Vector2, r: float, from: float, to: float, color: Color, w: float, points: int = 32) -> void:
	draw_arc(c, r, from, to, points, Color(color, color.a * 0.12), w * 4.0, true)
	draw_arc(c, r, from, to, points, Color(color, color.a * 0.3), w * 2.2, true)
	draw_arc(c, r, from, to, points, color, w, true)


func _glow_polyline(pts: PackedVector2Array, color: Color, w: float) -> void:
	draw_polyline(pts, Color(color, color.a * 0.12), w * 4.0, true)
	draw_polyline(pts, Color(color, color.a * 0.3), w * 2.2, true)
	draw_polyline(pts, color, w, true)


static func diamond(c: Vector2, s: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0), c + Vector2(0, -s)])


func _draw_marker(index: int, color: Color, circle: bool, alpha: float, w: float, dashed: bool) -> void:
	var c: Vector2 = cell_center(index)
	var r: float = tile * 0.3
	var col := Color(color, alpha)
	if circle:
		if dashed:
			for k in 8:
				var a0: float = TAU * k / 8.0
				draw_arc(c, r, a0, a0 + TAU / 16.0, 4, col, w, true)
		else:
			draw_arc(c, r, 0.0, TAU, 32, col, w, true)
	else:
		var pts := diamond(c, r * 1.15)
		if dashed:
			for k in 4:
				draw_line(pts[k], pts[k].lerp(pts[k + 1], 0.35), col, w, true)
				draw_line(pts[k].lerp(pts[k + 1], 0.65), pts[k + 1], col, w, true)
		else:
			draw_polyline(pts, col, w, true)


func _draw_goal(index: int, color: Color, circle: bool, lit: float, w: float) -> void:
	var c: Vector2 = cell_center(index)
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
	var r: float = tile * (0.36 + 0.02 * pulse * (1.0 - lit))
	var col := Color(color, 0.55 + 0.25 * pulse + 0.2 * lit)
	if lit > 0.0:
		draw_rect(_cell_rect(index).grow(-tile * 0.06), Color(color, 0.12 * lit))
	if circle:
		_glow_arc(c, r, 0.0, TAU, col, w * (1.0 + lit))
	else:
		_glow_polyline(diamond(c, r * 1.15), col, w * (1.0 + lit))


func _draw_plate(index: int, pressed: float, w: float) -> void:
	var col: Color = Palette.GROUP[level.groups[index]]
	var rect := _cell_rect(index).grow(-tile * (0.17 + 0.04 * pressed))
	draw_rect(rect, Color(col, 0.10 + 0.35 * pressed))
	draw_rect(rect, Color(col, 0.10), false, w * 3.0)
	draw_rect(rect, col, false, w)
	_draw_group_symbol(rect.get_center(), level.groups[index], Color(col, 0.6 + 0.4 * pressed), tile * 0.1, w)


## Group 1 = dot, group 2 = ring: the plates and doors of a group share the symbol.
func _draw_group_symbol(c: Vector2, group: int, col: Color, size: float, w: float) -> void:
	if group == 1:
		draw_circle(c, size * 0.8, col, true, -1.0, true)
	else:
		draw_arc(c, size, 0.0, TAU, 16, col, w * 0.8, true)


func _draw_door(index: int, open: float, w: float) -> void:
	var col: Color = Palette.GROUP[level.groups[index]]
	var rect := _cell_rect(index)
	var vertical: bool = _door_is_vertical(index)
	# Closed: three glowing bars across the cell. They slide apart and fade as it opens.
	var bars := 3
	for k in bars:
		var f: float = (k + 1.0) / (bars + 1.0)
		var offset: float = (f - 0.5) * (1.0 + 0.9 * open)
		var alpha: float = 1.0 - open * 0.85
		var c := Color(col, alpha)
		var p0: Vector2
		var p1: Vector2
		if vertical:
			var x: float = rect.position.x + tile * clampf(0.5 + offset, 0.05, 0.95)
			p0 = Vector2(x, rect.position.y + tile * 0.1)
			p1 = Vector2(x, rect.end.y - tile * 0.1)
		else:
			var y: float = rect.position.y + tile * clampf(0.5 + offset, 0.05, 0.95)
			p0 = Vector2(rect.position.x + tile * 0.1, y)
			p1 = Vector2(rect.end.x - tile * 0.1, y)
		draw_line(p0, p1, Color(c, c.a * 0.2), w * 4.0)
		draw_line(p0, p1, c, w * 1.4)
	draw_rect(rect.grow(-tile * 0.06), Color(col, 0.25 + 0.15 * (1.0 - open)), false, 1.0)
	_draw_group_symbol(rect.get_center(), level.groups[index], Color(col, 0.9 - 0.5 * open), tile * 0.09, w)


## Bars run across the passage: walls left and right mean pieces cross it vertically, so the bars lie horizontally.
func _door_is_vertical(index: int) -> bool:
	var p: Vector2i = level.pos_of(index)
	return not (_is_wall(p.x - 1, p.y) and _is_wall(p.x + 1, p.y))


func _draw_pit(index: int, w: float) -> void:
	var c: Vector2 = cell_center(index)
	var r: float = tile * 0.38
	draw_circle(c, r, Palette.PIT, true, -1.0, true)
	_glow_arc(c, r, 0.0, TAU, Palette.PIT_RIM, w)
	for k in 3:
		var a0: float = _time * 1.6 + TAU * k / 3.0
		draw_arc(c, r * 0.62, a0, a0 + 1.4, 10, Color(Palette.PIT_RIM, 0.35), w * 0.8, true)
		draw_arc(c, r * 0.3, -a0 * 1.3, -a0 * 1.3 + 1.2, 8, Color(Palette.PIT_RIM, 0.25), w * 0.7, true)


func _draw_swap(index: int, w: float) -> void:
	var c: Vector2 = cell_center(index)
	var r: float = tile * 0.27
	var spin: float = _time * 0.8
	draw_rect(_cell_rect(index).grow(-tile * 0.12), Color(Palette.SWAP, 0.08))
	for k in 2:
		var a0: float = spin + PI * k
		_glow_arc(c, r, a0 + 0.25, a0 + PI - 0.25, Palette.SWAP, w, 16)
		var tip: Vector2 = c + Vector2.from_angle(a0 + PI - 0.25) * r
		var tangent: Vector2 = Vector2.from_angle(a0 + PI - 0.25 + PI * 0.5)
		var normal: Vector2 = Vector2.from_angle(a0 + PI - 0.25)
		var head := tile * 0.09
		draw_colored_polygon(PackedVector2Array([tip + tangent * head, tip - normal * head * 0.8, tip + normal * head * 0.8]), Palette.SWAP)
