extends RefCounted
## Colors shared by the game screens. Piece colors are paired with distinct
## shapes (circle / diamond) so color is never the only cue: cyan vs orange
## also stays apart for the common red-green color blindness types.

const BACKGROUND := Color("080a16")
const BACKGROUND_GLOW := Color("141a3c")
const FLOOR := Color("10142c")
const FLOOR_EDGE := Color("1c2350")
const WALL_FILL := Color("0d1022")
const WALL_LINE := Color("6a5cff")
const PIECE_A := Color("39e6ff")
const PIECE_B := Color("ffa62b")
## Plate/door groups: index 1 = lime, 2 = violet. Groups also differ by symbol.
const GROUP := [Color("ffffff"), Color("8dff5a"), Color("ff5af0")]
const PIT := Color("020208")
const PIT_RIM := Color("ff3d7f")
const SWAP := Color("c9b8ff")
const TEXT := Color("e8ecff")
const TEXT_DIM := Color("7d86b8")
const ACCENT := Color("ffe45a")
