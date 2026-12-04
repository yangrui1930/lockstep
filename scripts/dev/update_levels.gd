extends SceneTree
## Recomputes each level's optimal move count with the solver and writes it back
## as the level's `par` line. Used by tools/levels.sh.

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Solver = preload("res://scripts/core/solver.gd")


func _initialize() -> void:
	var status := 0
	for world in LevelLibrary.WORLDS:
		var path: String = world["file"]
		if not FileAccess.file_exists(path):
			continue
		var text: String = FileAccess.get_file_as_string(path)
		var res := LevelParser.parse(text, path)
		for e in res.errors:
			print("ERROR " + e)
			status = 1
		var pars := {}
		for lv: Level in res.levels:
			var sol := Solver.solve(lv)
			if not sol.solvable:
				print("UNSOLVABLE %s (%s)" % [lv.id, lv.title])
				status = 1
				continue
			pars[lv.id] = sol.moves
			if lv.par != sol.moves:
				print("%-5s par %d -> %d" % [lv.id, lv.par, sol.moves])
		var updated: String = LevelParser.with_pars(text, pars)
		if updated != text:
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(updated)
			f.close()
			print("wrote " + ProjectSettings.globalize_path(path))
	quit(status)
