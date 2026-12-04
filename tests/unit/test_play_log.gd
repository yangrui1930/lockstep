extends "res://tests/test_case.gd"

const PlayLog = preload("res://scripts/core/play_log.gd")


func test_attempt_serializes() -> void:
	var a := PlayLog.Attempt.new("1-2", 6, 1000)
	a.steps = 9
	a.undos = 2
	a.won = true
	a.final_moves = 7
	var d: Dictionary = a.to_dict(13500, 1800000000.0)
	assert_eq(d["id"], "1-2")
	assert_eq(d["seconds"], 12.5)
	assert_eq(d["undos"], 2)
	assert_true(d["won"])
	var back: Array[Dictionary] = PlayLog.parse_lines(JSON.stringify(d) + "\nnot json\n\n")
	assert_eq(back.size(), 1, "bad lines are skipped")
	assert_eq(back[0]["moves"], 7.0)


func test_summary_counts_until_first_win() -> void:
	var lines: Array[Dictionary] = [
		{"id": "1-1", "par": 6, "won": false, "seconds": 30.0, "undos": 3, "steps": 10},
		{"id": "1-1", "par": 6, "won": true, "moves": 8, "seconds": 20.0, "undos": 1, "steps": 8},
		{"id": "1-1", "par": 6, "won": true, "moves": 6, "seconds": 9.0, "steps": 6},
		{"id": "1-2", "par": 5, "won": false, "seconds": 5.0, "hints": 1},
	]
	var s: Dictionary = PlayLog.summarize(lines)
	assert_eq(s["1-1"]["attempts"], 2)
	assert_almost_eq(s["1-1"]["seconds"], 50.0)
	assert_eq(s["1-1"]["undos"], 4)
	assert_true(s["1-1"]["solved"])
	assert_eq(s["1-1"]["first_moves"], 8)
	assert_eq(s["1-1"]["replays"], 1)
	assert_false(s["1-2"]["solved"])
	assert_eq(s["1-2"]["hints"], 1)


func test_spearman() -> void:
	assert_almost_eq(PlayLog.spearman([1, 2, 3, 4], [10, 20, 30, 40]), 1.0)
	assert_almost_eq(PlayLog.spearman([1, 2, 3, 4], [4, 3, 2, 1]), -1.0)
	assert_almost_eq(PlayLog.spearman([1, 2, 2, 3], [1, 2, 2, 3]), 1.0)
	assert_true(is_nan(PlayLog.spearman([1, 2], [1, 2])))
