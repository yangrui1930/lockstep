extends Node2D
## Draws the static board (floor, walls, goals, plates, doors, pits, swap tiles,
## start markers). Pieces are separate nodes (piece_view.gd).
## Local origin = top-left corner of cell (0, 0).

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Palette = preload("res://scenes/game/palette.gd")

var level: Level
var tile: float = 64.0
## Current piece positions, for door states and goal highlights.
var a: int = -1
var b: int = -1


func setup(p_level: Level, p_tile: float) -> void:
	level = p_level
	tile = p_tile
	queue_redraw()


func set_state(p_a: int, p_b: int) -> void:
	a = p_a
	b = p_b
	queue_redraw()


func cell_center(index: int) -> Vector2:
	var p: Vector2i = level.pos_of(index)
	return Vector2((p.x + 0.5) * tile, (p.y + 0.5) * tile)


func _draw() -> void:
	if level == null:
		return
	for i in level.cell_count():
		var t: int = level.tiles[i]
		if t == Level.Tile.VOID:
			continue
		var p: Vector2i = level.pos_of(i)
		var rect := Rect2(p.x * tile, p.y * tile, tile, tile)
		if t == Level.Tile.WALL:
			draw_rect(rect.grow(-1.0), Palette.WALL)
			draw_rect(rect.grow(-3.0), Palette.WALL_EDGE, false, 2.0)
			continue
		draw_rect(rect.grow(-1.0), Palette.FLOOR)
		draw_rect(rect.grow(-1.0), Palette.FLOOR_LINE, false, 1.0)
		var c: Vector2 = rect.get_center()
		match t:
			Level.Tile.PIT:
				draw_rect(rect.grow(-tile * 0.1), Palette.PIT)
				draw_rect(rect.grow(-tile * 0.1), Palette.PIT_RIM, false, 2.0)
			Level.Tile.SWAP:
				draw_arc(c, tile * 0.28, PI * 0.15, PI * 0.85, 12, Palette.SWAP, 3.0)
				draw_arc(c, tile * 0.28, PI * 1.15, PI * 1.85, 12, Palette.SWAP, 3.0)
			Level.Tile.PLATE:
				var col: Color = Palette.GROUP[level.groups[i]]
				draw_rect(rect.grow(-tile * 0.2), col * Color(1, 1, 1, 0.35))
				draw_rect(rect.grow(-tile * 0.2), col, false, 2.0)
			Level.Tile.DOOR:
				var col: Color = Palette.GROUP[level.groups[i]]
				if Rules.is_door_open(level, i, a, b):
					draw_rect(rect.grow(-tile * 0.12), col * Color(1, 1, 1, 0.5), false, 1.0)
				else:
					for k in 3:
						var x: float = rect.position.x + tile * (0.25 + 0.25 * k)
						draw_line(Vector2(x, rect.position.y + tile * 0.12), Vector2(x, rect.end.y - tile * 0.12), col, 4.0)
	_draw_marker(level.start_a, Palette.PIECE_A, true, 0.18, 1.0)
	_draw_marker(level.start_b, Palette.PIECE_B, false, 0.18, 1.0)
	_draw_marker(level.goal_a, Palette.PIECE_A, true, 1.0, 3.0)
	_draw_marker(level.goal_b, Palette.PIECE_B, false, 1.0, 3.0)


## Outline of a piece's shape: circle for A, diamond for B.
func _draw_marker(index: int, color: Color, circle: bool, alpha: float, width: float) -> void:
	var c: Vector2 = cell_center(index)
	var col := Color(color, alpha)
	var r: float = tile * 0.3
	if circle:
		draw_arc(c, r, 0.0, TAU, 32, col, width, true)
	else:
		var pts := PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 1.15, 0), c + Vector2(0, r * 1.15), c + Vector2(-r * 1.15, 0), c + Vector2(0, -r * 1.15)])
		draw_polyline(pts, col, width, true)
