extends "res://tests/test_case.gd"

const SaveData = preload("res://scripts/core/save_data.gd")
const TEST_PATH := "user://test_save.json"
const IDS := ["1-1", "1-2", "1-3", "1-4"]


func after_each() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


func test_record_keeps_the_best() -> void:
	var s := SaveData.new()
	assert_true(s.record("1-1", 9))
	assert_false(s.record("1-1", 12))
	assert_true(s.record("1-1", 7))
	assert_eq(s.best["1-1"], 7)
	assert_true(s.is_perfect("1-1", 7))
	assert_false(s.is_perfect("1-1", 6))


func test_unlock_allows_skipping_one_level() -> void:
	var s := SaveData.new()
	var ids := PackedStringArray(IDS)
	assert_true(s.is_unlocked(0, ids))
	assert_false(s.is_unlocked(1, ids))
	s.record("1-1", 5)
	assert_true(s.is_unlocked(1, ids))
	assert_true(s.is_unlocked(2, ids), "1-3 opens when 1-1 is solved (skip 1-2)")
	assert_false(s.is_unlocked(3, ids))
	assert_eq(s.next_level(ids), 1)


func test_dict_roundtrip() -> void:
	var s := SaveData.new()
	s.record("2-3", 11)
	s.music_volume = 0.25
	s.fullscreen = true
	var t: SaveData = SaveData.from_json(s.to_json())
	assert_eq(t.best, {"2-3": 11})
	assert_almost_eq(t.music_volume, 0.25)
	assert_true(t.fullscreen)


func test_damaged_data_falls_back_to_defaults() -> void:
	var t: SaveData = SaveData.from_json("{not json")
	assert_eq(t.best.size(), 0)
	assert_almost_eq(t.sfx_volume, 0.8)
	var u: SaveData = SaveData.from_dict({"best": {"1-1": "x", "1-2": 4, "1-3": -2}, "settings": {"music_volume": 7, "fullscreen": "yes"}})
	assert_eq(u.best, {"1-2": 4})
	assert_almost_eq(u.music_volume, 1.0)
	assert_false(u.fullscreen)


func test_file_write_and_read() -> void:
	var s := SaveData.new()
	s.record("1-4", 8)
	s.master_volume = 0.5
	assert_eq(s.save_file(TEST_PATH), OK)
	var t: SaveData = SaveData.load_file(TEST_PATH)
	assert_eq(t.best, {"1-4": 8})
	assert_almost_eq(t.master_volume, 0.5)
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"))


func test_missing_file_gives_defaults() -> void:
	var t: SaveData = SaveData.load_file("user://does_not_exist.json")
	assert_eq(t.best.size(), 0)


func test_hinted_solve_is_not_perfect() -> void:
	var s := SaveData.new()
	s.record("1-1", 6, true)
	assert_true(s.is_solved("1-1"))
	assert_false(s.is_perfect("1-1", 6), "a hinted solve at par is not perfect")
	s.record("1-1", 6, false)
	assert_true(s.is_perfect("1-1", 6), "solving it again without a hint makes it perfect")


func test_version_1_save_keeps_perfect_marks() -> void:
	var s = SaveData.from_json('{"version": 1, "best": {"1-1": 6}}')
	assert_true(s.is_perfect("1-1", 6), "old saves had no hints, so best counts as clean")


func test_clean_best_and_record_play_round_trip() -> void:
	var s := SaveData.new()
	s.record("1-1", 8, true)
	s.record("1-2", 7)
	s.record_play = false
	s.language = "zh"
	var back = SaveData.from_json(s.to_json())
	assert_false(back.clean_best.has("1-1"))
	assert_eq(back.clean_best["1-2"], 7)
	assert_eq(back.best["1-1"], 8)
	assert_false(back.record_play)
	assert_eq(back.language, "zh")
