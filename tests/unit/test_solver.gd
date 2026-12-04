extends "res://tests/test_case.gd"

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const Solver = preload("res://scripts/core/solver.gd")


func _level(map: String) -> Level:
	var res := LevelParser.parse("level t\n" + map)
	assert_eq(res.errors.size(), 0, ", ".join(res.errors))
	return res.levels[0]


func test_trivial_level() -> void:
	var lv := _level("#######\n#A..a.#\n#B..b.#\n#######\n")
	var sol := Solver.solve(lv)
	assert_true(sol.solvable)
	assert_eq(sol.moves, 3)
	assert_eq(Level.moves_to_string(sol.path), "RRR")


func test_uses_wall_to_offset_pieces() -> void:
	# A must stop at the wall while B keeps going.
	var lv := _level("########\n#A..a#.#\n#B....b#\n########\n")
	var sol := Solver.solve(lv)
	assert_eq(sol.moves, 5)
	assert_true(Solver.check_solution(lv, sol.path))


func test_unsolvable_level() -> void:
	# Both goals need different offsets and nothing can desync the pieces.
	var lv := _level("#######\n#A.a..#\n#B...b#\n#######\n")
	var sol := Solver.solve(lv)
	assert_false(sol.solvable)
	assert_eq(sol.moves, -1)
	assert_true(sol.reachable > 1)


func test_solution_is_optimal_compared_to_explore() -> void:
	var lv := _level("#######\n#A#..a#\n#...#.#\n#B..b.#\n#######\n")
	var sol := Solver.solve(lv)
	var g := Solver.explore(lv)
	assert_eq(g.dist_to_goal[g.start], sol.moves)
	assert_eq(g.states.size(), sol.reachable if not sol.solvable else g.states.size())


func test_explore_marks_dead_ends() -> void:
	var lv := _level("#######\n#A.a..#\n#B...b#\n#######\n")
	var g := Solver.explore(lv)
	assert_eq(g.goal_states.size(), 0)
	assert_eq(g.dist_to_goal[g.start], -1)
