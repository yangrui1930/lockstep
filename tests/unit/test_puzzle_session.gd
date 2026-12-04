extends "res://tests/test_case.gd"

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const PuzzleSession = preload("res://scripts/core/puzzle_session.gd")


func _session() -> PuzzleSession:
	var res := LevelParser.parse("level t\n#######\n#A..a.#\n#B..b.#\n#######\n")
	return PuzzleSession.new(res.levels[0])


func test_move_counts_and_wins() -> void:
	var s := _session()
	for i in 3:
		s.move(Level.RIGHT)
	assert_eq(s.moves, 3)
	assert_true(s.is_won())


func test_blocked_move_is_not_recorded() -> void:
	var s := _session()
	var r := s.move(Level.LEFT)
	assert_false(r.changed())
	assert_eq(s.moves, 0)
	assert_false(s.can_undo())


func test_undo_is_unlimited_and_exact() -> void:
	var s := _session()
	s.move(Level.RIGHT)
	s.move(Level.RIGHT)
	assert_true(s.undo())
	assert_eq(s.moves, 1)
	assert_eq(s.level.pos_of(s.a), Vector2i(2, 1))
	assert_true(s.undo())
	assert_eq(s.a, s.level.start_a)
	assert_false(s.undo())


func test_restart_can_be_undone() -> void:
	var s := _session()
	s.move(Level.RIGHT)
	s.move(Level.RIGHT)
	var a_before: int = s.a
	assert_true(s.restart())
	assert_eq(s.moves, 0)
	assert_eq(s.a, s.level.start_a)
	assert_false(s.restart(), "restart at the start does nothing")
	assert_true(s.undo())
	assert_eq(s.a, a_before)
	assert_eq(s.moves, 2)
