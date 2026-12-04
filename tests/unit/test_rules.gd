extends "res://tests/test_case.gd"
## One test per rule in docs/design/GDD.md "规则".

const Level = preload("res://scripts/core/level.gd")
const LevelParser = preload("res://scripts/core/level_parser.gd")
const Rules = preload("res://scripts/core/rules.gd")

const U := Level.UP
const R := Level.RIGHT
const D := Level.DOWN
const L := Level.LEFT


func _level(map: String, mirror: bool = false) -> Level:
	var text := "level t\n%s%s" % ["mirror\n" if mirror else "", map]
	var res := LevelParser.parse(text)
	assert_eq(res.errors.size(), 0, ", ".join(res.errors))
	return res.levels[0]


## Steps from the level's start and returns [pos_a, pos_b] as Vector2i.
func _after(lv: Level, dir: int) -> Array:
	var r := Rules.step(lv, lv.start_a, lv.start_b, dir)
	return [lv.pos_of(r.after_a), lv.pos_of(r.after_b)]


func test_both_pieces_move_together() -> void:
	var lv := _level("#######\n#A...a#\n#B...b#\n#######\n")
	assert_eq(_after(lv, R), [Vector2i(2, 1), Vector2i(2, 2)])


func test_wall_blocks_only_the_piece_that_hits_it() -> void:
	var lv := _level("######\n#A#.a#\n#B..b#\n######\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_eq(lv.pos_of(r.after_a), Vector2i(1, 1))
	assert_eq(lv.pos_of(r.after_b), Vector2i(2, 2))
	assert_true(r.bumped_a)
	assert_false(r.bumped_b)


func test_edge_of_board_blocks() -> void:
	var lv := _level("A.a\nB.b\n")
	assert_eq(_after(lv, L), [Vector2i(0, 0), Vector2i(0, 1)])
	assert_false(Rules.step(lv, lv.start_a, lv.start_b, L).changed())


func test_void_blocks() -> void:
	var lv := _level("#####\n#A a#\n#B.b#\n#####\n")
	assert_eq(_after(lv, R), [Vector2i(1, 1), Vector2i(2, 2)])


func test_follower_moves_into_cell_being_vacated() -> void:
	# A is directly behind B; both step right and stay adjacent.
	var lv := _level("######\n#AB.b#\n#...a#\n######\n")
	assert_eq(_after(lv, R), [Vector2i(2, 1), Vector2i(3, 1)])


func test_follower_is_blocked_when_leader_is_blocked() -> void:
	var lv := _level("#####\n#AB#.\n#ab..\n#####\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_false(r.changed())
	assert_true(r.blocked_a)
	assert_true(r.bumped_b)


func test_mirror_reverses_left_and_right_for_b() -> void:
	var lv := _level("#######\n#.A...#\n#...B.#\n#a.b..#\n#######\n", true)
	assert_eq(_after(lv, R), [Vector2i(3, 1), Vector2i(3, 2)])
	assert_eq(_after(lv, L), [Vector2i(1, 1), Vector2i(5, 2)])
	assert_eq(_after(lv, D), [Vector2i(2, 2), Vector2i(4, 3)])


func test_mirror_pieces_aiming_at_same_cell_both_stop() -> void:
	var lv := _level("#####\n#A.B#\n#a.b#\n#####\n", true)
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_false(r.changed())
	assert_true(r.blocked_a and r.blocked_b)


func test_mirror_pieces_cannot_pass_through_each_other() -> void:
	var lv := _level("####\n#AB#\n#ab#\n####\n", true)
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_false(r.changed())
	assert_true(r.blocked_a and r.blocked_b)


func test_closed_door_blocks_and_plate_opens_it() -> void:
	var lv := _level("######\n#ApP.#\n#B.ab#\n######\n")
	# A steps onto the plate; the door was closed at the start of the move.
	var r1 := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_eq(lv.pos_of(r1.after_a), Vector2i(2, 1))
	var door: int = lv.index_of(Vector2i(3, 1))
	assert_true(Rules.is_door_open(lv, door, r1.after_a, r1.after_b))
	assert_false(Rules.is_door_open(lv, door, lv.start_a, lv.start_b))


func test_door_uses_state_at_start_of_move() -> void:
	# B stands on the plate, A waits in front of the door. Moving right: B leaves
	# the plate, but the door was open when the move started, so A goes in.
	var lv := _level("######\n#.AP.#\n#B.p.#\n#ab..#\n######\n")
	var door: int = lv.index_of(Vector2i(3, 1))
	var plate: int = lv.index_of(Vector2i(3, 2))
	var r := Rules.step(lv, lv.start_a, plate, R)
	assert_eq(r.after_a, door)
	assert_eq(lv.pos_of(r.after_b), Vector2i(4, 2))
	assert_true(Rules.is_door_open(lv, door, r.after_a, r.after_b), "occupied door stays open")


func test_door_closes_when_plate_released_and_door_empty() -> void:
	var lv := _level("######\n#.AP.#\n#.Bp.#\n#ab..#\n######\n")
	var door: int = lv.index_of(Vector2i(3, 1))
	var plate: int = lv.index_of(Vector2i(3, 2))
	assert_true(Rules.is_door_open(lv, door, lv.start_a, plate))
	assert_false(Rules.is_door_open(lv, door, lv.start_a, lv.start_b))


func test_plate_groups_are_independent() -> void:
	var lv := _level("#######\n#ApqPQ#\n#B..ab#\n#######\n")
	var plate_p: int = lv.index_of(Vector2i(2, 1))
	var door_p: int = lv.index_of(Vector2i(4, 1))
	var door_q: int = lv.index_of(Vector2i(5, 1))
	assert_true(Rules.is_door_open(lv, door_p, plate_p, lv.start_b))
	assert_false(Rules.is_door_open(lv, door_q, plate_p, lv.start_b))


func test_pit_sends_piece_back_to_its_start() -> void:
	var lv := _level("######\n#Ax.a#\n#B..b#\n######\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_true(r.fell_a)
	assert_eq(r.mid_a, lv.index_of(Vector2i(2, 1)))
	assert_eq(r.after_a, lv.start_a)
	assert_eq(lv.pos_of(r.after_b), Vector2i(2, 2))


func test_pit_respawn_on_occupied_start_is_invalid() -> void:
	# B follows A into A's start cell while A falls into the pit next to it.
	var lv := _level("#######\n#.Ax..#\n#.a.Bb#\n#######\n")
	var b_pos: int = lv.index_of(Vector2i(1, 1))
	var r := Rules.step(lv, lv.start_a, b_pos, R)
	assert_true(r.invalid)
	assert_eq(r.after_a, lv.start_a)
	assert_eq(r.after_b, b_pos)
	assert_false(r.changed())


func test_both_falling_respawn_both() -> void:
	var lv := _level("#####\n#Ax.#\n#Bx.#\n#ab.#\n#####\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_true(r.fell_a and r.fell_b)
	assert_false(r.changed())


func test_swap_tile_exchanges_pieces() -> void:
	var lv := _level("######\n#As..#\n#B..a#\n#...b#\n######\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_true(r.swapped)
	assert_eq(lv.pos_of(r.after_a), Vector2i(2, 2))
	assert_eq(lv.pos_of(r.after_b), Vector2i(2, 1))


func test_swap_happens_once_when_both_enter_swap_tiles() -> void:
	var lv := _level("######\n#As..#\n#Bs.a#\n#...b#\n######\n")
	var r := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_true(r.swapped)
	assert_eq(lv.pos_of(r.after_a), Vector2i(2, 2))
	assert_eq(lv.pos_of(r.after_b), Vector2i(2, 1))


func test_standing_on_swap_tile_does_not_trigger() -> void:
	var lv := _level("######\n#As#.#\n#B..a#\n#...b#\n######\n")
	var on_swap: int = lv.index_of(Vector2i(2, 1))
	var r := Rules.step(lv, on_swap, lv.start_b, R)
	assert_true(r.bumped_a)
	assert_false(r.swapped)


func test_win_needs_both_on_their_own_goals() -> void:
	var lv := _level("######\n#A.a.#\n#B.b.#\n######\n")
	var r1 := Rules.step(lv, lv.start_a, lv.start_b, R)
	assert_false(r1.won)
	var r2 := Rules.step(lv, r1.after_a, r1.after_b, R)
	assert_true(r2.won)
	var lv_swapped := _level("######\n#A.b.#\n#B.a.#\n######\n")
	var s := Rules.step(lv_swapped, lv_swapped.start_a, lv_swapped.start_b, R)
	s = Rules.step(lv_swapped, s.after_a, s.after_b, R)
	assert_false(s.won, "each piece needs its own goal")
