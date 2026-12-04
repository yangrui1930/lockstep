extends "res://tests/test_case.gd"
## Expected values come from tools/gen/levelgen.py --metrics, so this also checks
## that the Python design aid and the GDScript metrics agree.

const LevelParser = preload("res://scripts/core/level_parser.gd")
const LevelMetrics = preload("res://scripts/core/level_metrics.gd")

const NOTCH := "level t\n#######\n#A....#\n#.#.#.#\n#....a#\n#B#..b#\n#######\n"
const CROSSING := "level t\n#########\n#A..#...#\n#.#...#.#\n#...#..a#\n#B#...#b#\n#########\n"


func test_notch() -> void:
	var m := LevelMetrics.compute(LevelParser.parse(NOTCH).levels[0])
	assert_eq(m["par"], 7)
	assert_eq(m["states"], 268)
	assert_eq(m["traps"], 1)
	assert_eq(m["solutions"], 2)
	assert_almost_eq(m["score"], 6.52, 0.011)


func test_crossing() -> void:
	var m := LevelMetrics.compute(LevelParser.parse(CROSSING).levels[0])
	assert_eq(m["par"], 11)
	assert_eq(m["states"], 454)
	assert_eq(m["traps"], 2)
	assert_eq(m["solutions"], 1)
	assert_almost_eq(m["score"], 10.40, 0.011)


func test_unsolvable_has_no_score() -> void:
	var m := LevelMetrics.compute(LevelParser.parse("level t\n#######\n#A.a..#\n#B...b#\n#######\n").levels[0])
	assert_eq(m["par"], -1)
	assert_eq(m["dead_ratio"], 1.0)
