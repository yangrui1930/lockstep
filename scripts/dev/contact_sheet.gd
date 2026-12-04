extends SceneTree
## Tiles level screenshots into one image per world so they can be reviewed at a
## glance: godot --headless -s res://scripts/dev/contact_sheet.gd -- --dir=<abs dir>
## Writes <dir>/world<N>.png (4×2 grid, each shot at half size).

const CliArgs = preload("res://scripts/core/cli_args.gd")


func _init() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	var dir: String = args.get("dir", "")
	for w in range(1, 6):
		var sheet: Image = null
		for i in range(1, 9):
			var path := "%s/%d-%d.png" % [dir, w, i]
			if not FileAccess.file_exists(path):
				continue
			var img := Image.load_from_file(path)
			img.convert(Image.FORMAT_RGBA8)
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			if sheet == null:
				sheet = Image.create(img.get_width() * 4, img.get_height() * 2, false, Image.FORMAT_RGBA8)
			var cell := Vector2i(((i - 1) % 4) * img.get_width(), ((i - 1) / 4) * img.get_height())
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell)
		if sheet != null:
			sheet.save_png("%s/world%d.png" % [dir, w])
			print("%s/world%d.png" % [dir, w])
	quit()
