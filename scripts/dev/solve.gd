extends SceneTree
## Prints the solver's verdict for every level (or one file):
##   godot --headless --path . -s res://scripts/dev/solve.gd -- [--file=res://data/levels/world1.txt]

const CliArgs = preload("res://scripts/core/cli_args.gd")
const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Solver = preload("res://scripts/core/solver.gd")


func _initialize() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	var levels: Array = []
	if args.has("file"):
		var res := LevelParser.parse(FileAccess.get_file_as_string(args["file"]), args["file"])
		for e in res.errors:
			print("ERROR ", e)
		levels = res.levels
	else:
		for e in LevelLibrary.errors():
			print("ERROR ", e)
		levels = LevelLibrary.all()
	for lv: Level in levels:
		var t0 := Time.get_ticks_usec()
		var sol := Solver.solve(lv)
		var g := Solver.explore(lv)
		var dead := 0
		for s in g.states:
			if g.dist_to_goal[s] == -1:
				dead += 1
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		print("%-5s %-16s par=%3d stored=%3d states=%5d dead=%5d  %s  (%.1f ms)" % [
			lv.id, lv.title, sol.moves, lv.par, g.states.size(), dead, Level.moves_to_string(sol.path), ms])
	quit()
