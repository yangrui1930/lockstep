extends Node2D
## One piece, drawn around its origin: a filled circle (A) or diamond (B).
## The game screen moves it with tweens on position / scale / rotation.

var color: Color = Color.WHITE
var circle: bool = true
var tile: float = 64.0


func setup(p_color: Color, p_circle: bool, p_tile: float) -> void:
	color = p_color
	circle = p_circle
	tile = p_tile
	queue_redraw()


func _draw() -> void:
	var r: float = tile * 0.3
	if circle:
		draw_circle(Vector2.ZERO, r, color, true, -1.0, true)
	else:
		var s: float = r * 1.15
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s), Vector2(s, 0), Vector2(0, s), Vector2(-s, 0)]), color)
