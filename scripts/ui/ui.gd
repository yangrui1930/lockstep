extends RefCounted
## Shared look for menus: a Theme built in code (neon outline buttons, focus
## glow) plus small helpers the menu scenes use.

const Palette = preload("res://scenes/game/palette.gd")

static var _theme: Theme
## --touch forces the touch layout on desktop (screenshots, tests).
static var force_touch: bool = false


## Touch layout: swipe to move, on-screen buttons instead of key hints.
static func touch_mode() -> bool:
	return force_touch or DisplayServer.is_touchscreen_available()


## Height of the strip at the bottom of the screen that the system keeps for
## itself (the iPhone home indicator), in viewport units. 0 on desktop and web.
static func safe_bottom(vp: Viewport) -> float:
	if not OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return 0.0
	var win: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if win.y <= 0 or safe.size.y <= 0:
		return 0.0
	var inset: int = maxi(0, win.y - safe.end.y)
	return inset * vp.get_visible_rect().size.y / win.y


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 22
	t.set_color("font_color", "Label", Palette.TEXT)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state, "Button", _button_box(state))
	t.set_color("font_color", "Button", Palette.TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Palette.ACCENT)
	t.set_color("font_disabled_color", "Button", Palette.TEXT_DIM * Color(1, 1, 1, 0.6))
	t.set_font_size("font_size", "Button", 24)
	var grabber := _circle_texture(18, Palette.PIECE_A)
	t.set_icon("grabber", "HSlider", grabber)
	t.set_icon("grabber_highlight", "HSlider", _circle_texture(20, Color.WHITE))
	var slider := StyleBoxFlat.new()
	slider.bg_color = Palette.FLOOR_EDGE
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	slider.set_corner_radius_all(3)
	t.set_stylebox("slider", "HSlider", slider)
	var fill := slider.duplicate()
	fill.bg_color = Palette.PIECE_A
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Palette.ACCENT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(4)
	focus.expand_margin_left = 6
	focus.expand_margin_right = 6
	focus.expand_margin_top = 6
	focus.expand_margin_bottom = 6
	t.set_stylebox("focus", "HSlider", focus)
	t.set_stylebox("focus", "CheckButton", focus)
	t.set_color("font_color", "CheckButton", Palette.TEXT)
	t.set_color("font_focus_color", "CheckButton", Color.WHITE)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)
	t.set_font_size("font_size", "CheckButton", 22)
	t.set_icon("checked", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked", "CheckButton", _switch_texture(false))
	t.set_icon("checked_disabled", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked_disabled", "CheckButton", _switch_texture(false))
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "CheckButton", empty)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(Palette.BACKGROUND, 0.94)
	panel.border_color = Palette.WALL_LINE
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(24)
	t.set_stylebox("panel", "PanelContainer", panel)
	_theme = t
	return t


static func _button_box(state: String) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(4)
	b.content_margin_left = 22
	b.content_margin_right = 22
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	b.set_border_width_all(2)
	match state:
		"normal":
			b.bg_color = Color(Palette.FLOOR, 0.9)
			b.border_color = Color(Palette.WALL_LINE, 0.55)
		"hover":
			b.bg_color = Color(Palette.FLOOR_EDGE, 0.95)
			b.border_color = Palette.WALL_LINE
		"pressed":
			b.bg_color = Color(Palette.FLOOR_EDGE, 1.0)
			b.border_color = Palette.ACCENT
		"focus":
			b.bg_color = Color(Palette.FLOOR_EDGE, 0.95)
			b.border_color = Palette.ACCENT
			b.shadow_color = Color(Palette.ACCENT, 0.25)
			b.shadow_size = 8
		"disabled":
			b.bg_color = Color(Palette.FLOOR, 0.5)
			b.border_color = Color(Palette.FLOOR_EDGE, 0.8)
	return b


static func _circle_texture(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	for y in size:
		for x in size:
			var d: float = Vector2(x - c, y - c).length()
			var a: float = clampf(c - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(color, a))
	return ImageTexture.create_from_image(img)


## A pill-shaped on/off switch for CheckButton (the default icons are nearly
## invisible on the dark background).
static func _switch_texture(on: bool) -> ImageTexture:
	var w := 56
	var h := 30
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r: float = h * 0.5
	var track: Color = Color(Palette.PIECE_A, 0.85) if on else Palette.FLOOR_EDGE
	var rim: Color = Palette.PIECE_A if on else Palette.WALL_LINE
	var knob_x: float = w - r if on else r
	for y in h:
		for x in w:
			var px := Vector2(x + 0.5, y + 0.5)
			var cx: float = clampf(px.x, r, w - r)
			var d: float = px.distance_to(Vector2(cx, r))
			var a: float = clampf(r - d, 0.0, 1.0)
			var c: Color = rim if d > r - 2.0 else track
			var kd: float = px.distance_to(Vector2(knob_x, r))
			var ka: float = clampf(r - 4.0 - kd, 0.0, 1.0)
			c = c.lerp(Color.WHITE, ka)
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)


## Full-screen dark background with a slow neon grid, added behind a menu.
static func add_background(parent: Node) -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.material = ShaderMaterial.new()
	bg.material.shader = preload("res://scenes/shared/background.gdshader")
	parent.add_child(bg)
	parent.move_child(bg, 0)


static func label(text: String, size: int, color: Color = Palette.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		Audio.play("ui_select")
		on_pressed.call())
	b.focus_entered.connect(func() -> void: Audio.play("ui_move", -6.0))
	return b


## Screens. Menus and the game switch between these with go().
const TITLE := "res://scenes/main/main.tscn"
const LEVELS := "res://scenes/levels/level_select.tscn"
const SETTINGS := "res://scenes/settings/settings.tscn"
const CREDITS := "res://scenes/credits/credits.tscn"
const GAME := "res://scenes/game/game.tscn"


static func go(node: Node, path: String) -> void:
	node.get_tree().change_scene_to_file.call_deferred(path)


## Standard menu screen: theme, animated background, fade-in, and a centered
## VBox the caller fills. Returns the VBox.
static func screen(root: Control, separation: int = 14) -> VBoxContainer:
	root.theme = theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_background(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", separation)
	center.add_child(box)
	fade_in(root)
	return box


static func back_button(on_pressed: Callable, text: String = "") -> Button:
	var b := Button.new()
	b.text = text if text != "" else TranslationServer.translate("Back")
	b.pressed.connect(func() -> void:
		Audio.play("ui_back")
		on_pressed.call())
	b.focus_entered.connect(func() -> void: Audio.play("ui_move", -6.0))
	return b


## Fades the scene in from black over `time` seconds.
static func fade_in(parent: Node, time: float = 0.25) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	parent.add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	var t := parent.create_tween()
	t.tween_property(rect, "modulate:a", 0.0, time)
	t.tween_callback(layer.queue_free)
