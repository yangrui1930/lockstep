extends SceneTree
## Writes assets/icons/ios_1024.png: the game icon (icon.svg) as an opaque,
## full-bleed 1024x1024 square. iOS rounds the corners itself, and App Store
## Connect rejects app icons with an alpha channel.
## Run: tools/_godot.sh --headless --path . -s tools/gen/ios_icon.gd

const SOURCE := "res://icon.svg"
const OUTPUT := "res://assets/icons/ios_1024.png"
const SIZE := 1024


func _init() -> void:
	var svg: String = FileAccess.get_file_as_string(SOURCE)
	# Square corners: drop the rounding on the background rectangle.
	svg = svg.replace(' rx="20"', "")
	var img := Image.new()
	var err: Error = img.load_svg_from_string(svg, SIZE / 128.0)
	if err != OK or img.get_width() != SIZE:
		push_error("ios_icon: could not render %s (%s)" % [SOURCE, error_string(err)])
		quit(1)
		return
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(OUTPUT.get_base_dir())
	err = img.save_png(OUTPUT)
	if err != OK:
		push_error("ios_icon: could not save %s" % OUTPUT)
		quit(1)
		return
	print("ios_icon: wrote ", OUTPUT)
	quit(0)
