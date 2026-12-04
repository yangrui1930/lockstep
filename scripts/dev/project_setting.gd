extends SceneTree
## Sets one project setting through ProjectSettings and saves project.godot, so
## Godot writes the file itself (see AGENTS.md). Values are parsed with
## str_to_var when --parse is given, otherwise stored as String.
##   godot --headless --path . -s res://scripts/dev/project_setting.gd -- \
##     --key=autoload/Progress --value='*res://scripts/autoload/progress.gd'

const CliArgs = preload("res://scripts/core/cli_args.gd")


func _initialize() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	if not args.has("key") or not args.has("value"):
		push_error("usage: --key=section/name --value=VALUE [--parse]")
		quit(1)
		return
	var value: Variant = str_to_var(args["value"]) if args.has("parse") else args["value"]
	ProjectSettings.set_setting(args["key"], value)
	var err := ProjectSettings.save()
	print("%s = %s (%s)" % [args["key"], var_to_str(value), error_string(err)])
	quit(0 if err == OK else 1)
