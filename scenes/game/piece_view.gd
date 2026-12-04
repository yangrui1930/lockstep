extends Node2D
## One piece: a glowing filled circle (A) or diamond (B), drawn around its origin.
## The game screen animates position / scale / rotation with tweens.
## `mirrored` adds a vertical axis line through B in mirror levels.

const Palette = preload("res://scenes/game/palette.gd")

static var _glow_texture: GradientTexture2D

var color: Color = Color.WHITE
var circle: bool = true
var tile: float = 64.0
var mirrored: bool = false
## 0..1: brightens the piece (on its goal, or on the win flash).
var lit: float = 0.0:
	set(value):
		lit = value
		queue_redraw()

var _glow: Sprite2D


func _ready() -> void:
	_glow = Sprite2D.new()
	_glow.texture = _get_glow_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.show_behind_parent = true
	add_child(_glow)
	_update_glow()


func setup(p_color: Color, p_circle: bool, p_tile: float, p_mirrored: bool = false) -> void:
	color = p_color
	circle = p_circle
	tile = p_tile
	mirrored = p_mirrored
	_update_glow()
	queue_redraw()


func _update_glow() -> void:
	if _glow == null:
		return
	_glow.modulate = Color(color, 0.55 + 0.35 * lit)
	_glow.scale = Vector2.ONE * (tile * 1.5 / 128.0)


static func _get_glow_texture() -> GradientTexture2D:
	if _glow_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.35, Color(1, 1, 1, 0.35))
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = g
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(0.5, 0.0)
		_glow_texture.width = 128
		_glow_texture.height = 128
	return _glow_texture


func _draw() -> void:
	_update_glow()
	var r: float = tile * 0.3
	var core: Color = color.lerp(Color.WHITE, 0.25 + 0.4 * lit)
	if circle:
		draw_circle(Vector2.ZERO, r, color, true, -1.0, true)
		draw_circle(Vector2.ZERO, r * 0.55, core, true, -1.0, true)
	else:
		var s: float = r * 1.2
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s), Vector2(s, 0), Vector2(0, s), Vector2(-s, 0)]), color)
		var c: float = s * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(0, -c), Vector2(c, 0), Vector2(0, c), Vector2(-c, 0)]), core)
	if mirrored:
		# Mirror axis: a thin vertical line through the diamond, past its tips.
		var h: float = r * 1.55
		draw_line(Vector2(0, -h), Vector2(0, h), Color(Palette.BACKGROUND, 0.9), maxf(3.0, tile * 0.06))
		draw_line(Vector2(0, -h), Vector2(0, h), Color(1, 1, 1, 0.85), maxf(1.0, tile * 0.02))
