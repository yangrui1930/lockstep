extends "res://tests/test_case.gd"

const LevelParser = preload("res://scripts/core/level_parser.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Hint = preload("res://scripts/core/hint.gd")


func _level(map: String):
	return LevelParser.parse("level t-1 T\n" + map + "\n").levels[0]


func test_following_hints_solves_every_level_in_par() -> void:
	for i in LevelLibrary.count():
		var lv = LevelLibrary.get_level(i)
		var hint := Hint.new(lv)
		var a: int = lv.start_a
		var b: int = lv.start_b
		var steps := 0
		while not Rules.is_won(lv, a, b) and steps <= lv.par:
			var d: int = hint.next_move(a, b)
			assert_true(d >= 0, "%s: no hint after %d steps" % [lv.id, steps])
			if d < 0:
				break
			var r: Rules.StepResult = Rules.step(lv, a, b, d)
			a = r.after_a
			b = r.after_b
			steps += 1
		assert_true(Rules.is_won(lv, a, b), "%s: hints did not win" % lv.id)
		assert_eq(steps, lv.par, "%s: hints should take exactly par moves" % lv.id)


func test_start_distance_is_par() -> void:
	var lv = LevelLibrary.get_level(0)
	assert_eq(Hint.new(lv).distance(lv.start_a, lv.start_b), lv.par)


func test_dead_ends_are_detected_and_get_no_hint() -> void:
	# 1-3 "Hold Up": most reachable states are dead ends (difficulty report).
	var lv = LevelLibrary.get_level(LevelLibrary.index_of("1-3"))
	var hint := Hint.new(lv)
	assert_false(hint.is_dead_end(lv.start_a, lv.start_b), "start is solvable")
	var dead := 0
	for s in hint.graph.states:
		var a: int = s / hint.graph.n
		var b: int = s % hint.graph.n
		if hint.is_dead_end(a, b):
			dead += 1
			assert_eq(hint.next_move(a, b), -1, "no hint in a dead end")
	assert_true(dead > 0, "1-3 should have dead-end states")


func test_no_hint_once_won() -> void:
	var lv = _level("#####\n#Aa.#\n#Bb.#\n#####")
	var hint := Hint.new(lv)
	var r: Rules.StepResult = Rules.step(lv, lv.start_a, lv.start_b, 1)
	assert_true(r.won)
	assert_eq(hint.next_move(r.after_a, r.after_b), -1)
