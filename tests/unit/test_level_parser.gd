extends "res://tests/test_case.gd"

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")

const TWO_LEVELS := """; a comment
level 1-1 First Steps
par 5
#######
#A..a.#
#B..b.#
#######

level 1-2 Mirror Test
mirror
#####
#AaP#
#Bbp#
#####
"""


func test_parses_header_and_map() -> void:
	var res := LevelParser.parse(TWO_LEVELS)
	assert_eq(res.errors.size(), 0, ", ".join(res.errors))
	assert_eq(res.levels.size(), 2)
	var lv: Level = res.levels[0]
	assert_eq(lv.id, "1-1")
	assert_eq(lv.title, "First Steps")
	assert_eq(lv.par, 5)
	assert_false(lv.mirror)
	assert_eq(lv.width, 7)
	assert_eq(lv.height, 4)
	assert_eq(lv.pos_of(lv.start_a), Vector2i(1, 1))
	assert_eq(lv.pos_of(lv.goal_b), Vector2i(4, 2))
	assert_eq(lv.tile_at(0), Level.Tile.WALL)
	assert_eq(lv.tile_at(lv.start_a), Level.Tile.FLOOR)


func test_mirror_plates_and_doors() -> void:
	var lv: Level = LevelParser.parse(TWO_LEVELS).levels[1]
	assert_true(lv.mirror)
	assert_eq(lv.par, -1)
	assert_eq(lv.plates.size(), 1)
	assert_eq(lv.doors.size(), 1)
	assert_eq(lv.groups[lv.doors[0]], 1)


func test_short_rows_are_padded_with_void() -> void:
	var res := LevelParser.parse("level x\n####\n#Aa#\n#Bb#\n###\n")
	var lv: Level = res.levels[0]
	assert_eq(lv.width, 4)
	assert_eq(lv.tile_at(lv.index_of(Vector2i(3, 3))), Level.Tile.VOID)


func test_reports_missing_piece() -> void:
	var res := LevelParser.parse("level bad\n####\n#Aa#\n####\n")
	assert_eq(res.levels.size(), 0)
	assert_true(res.errors.size() > 0)


func test_reports_door_without_plate() -> void:
	var res := LevelParser.parse("level bad\n#####\n#AaQ#\n#Bb.#\n#####\n")
	assert_eq(res.levels.size(), 0)
	assert_true(res.errors.size() > 0)


func test_reports_unknown_line() -> void:
	var res := LevelParser.parse("level bad\nspeed 3\n####\n#Aa#\n#Bb#\n####\n")
	assert_true(res.errors.size() > 0)


func test_with_pars_replaces_and_inserts() -> void:
	var text := LevelParser.with_pars(TWO_LEVELS, {"1-1": 7, "1-2": 3})
	var res := LevelParser.parse(text)
	assert_eq(res.errors.size(), 0, ", ".join(res.errors))
	assert_eq(res.levels[0].par, 7)
	assert_eq(res.levels[1].par, 3)
	assert_true(res.levels[1].mirror)
	assert_true(text.begins_with("; a comment"))


func test_moves_string_roundtrip() -> void:
	var moves := Level.string_to_moves("URDLLU")
	assert_eq(moves.size(), 6)
	assert_eq(Level.moves_to_string(moves), "URDLLU")
