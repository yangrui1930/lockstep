extends RefCounted
## Local play log for tuning the level order. One JSON object per line in
## user://playlog.jsonl, one line per attempt (from entering a level until it is
## won or left). Nothing is sent anywhere. The Progress autoload writes the
## lines; scripts/dev/playlog_report.gd reads them.

const VERSION := 1


## One attempt at one level.
class Attempt:
	extends RefCounted
	var id: String
	var par: int
	## Moves that changed something, including ones later undone.
	var steps: int = 0
	var undos: int = 0
	var restarts: int = 0
	var hints: int = 0
	## Times the player walked into a state the goal can't be reached from.
	var dead_entries: int = 0
	var won: bool = false
	var final_moves: int = 0
	var _started_msec: int = 0

	func _init(p_id: String, p_par: int, now_msec: int) -> void:
		id = p_id
		par = p_par
		_started_msec = now_msec

	func to_dict(now_msec: int, unix_time: float) -> Dictionary:
		return {
			"v": VERSION,
			"time": int(unix_time),
			"id": id,
			"par": par,
			"won": won,
			"moves": final_moves,
			"steps": steps,
			"undos": undos,
			"restarts": restarts,
			"hints": hints,
			"dead": dead_entries,
			"seconds": snappedf((now_msec - _started_msec) / 1000.0, 0.1),
		}


static func parse_lines(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var json := JSON.new()  # an instance fails quietly; JSON.parse_string logs errors
	for line in text.split("\n", false):
		if json.parse(line) != OK:
			continue
		var parsed: Variant = json.data
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("id"):
			out.append(parsed)
	return out


## Per level id, in log order: attempts and time until the first win, totals of
## undos / restarts / hints / dead ends over those attempts, and whether it was
## ever solved. Attempts after the first win (replays) are counted separately.
static func summarize(entries: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	for e in entries:
		var id: String = str(e.get("id", ""))
		if not out.has(id):
			out[id] = {
				"attempts": 0, "seconds": 0.0, "steps": 0, "undos": 0, "restarts": 0,
				"hints": 0, "dead": 0, "solved": false, "first_moves": 0, "replays": 0,
				"par": int(e.get("par", 0)),
			}
		var s: Dictionary = out[id]
		if s["solved"]:
			s["replays"] += 1
			continue
		s["attempts"] += 1
		s["seconds"] += float(e.get("seconds", 0.0))
		for key in ["steps", "undos", "restarts", "hints", "dead"]:
			s[key] += int(e.get(key, 0))
		if e.get("won", false):
			s["solved"] = true
			s["first_moves"] = int(e.get("moves", 0))
	return out


## Spearman rank correlation of two equal-length lists (ties get average ranks).
## 1 = same order, 0 = unrelated, -1 = reversed. NAN with fewer than 3 values.
static func spearman(xs: Array, ys: Array) -> float:
	if xs.size() != ys.size() or xs.size() < 3:
		return NAN
	var rx: Array = _ranks(xs)
	var ry: Array = _ranks(ys)
	var n: int = xs.size()
	var mx: float = 0.0
	var my: float = 0.0
	for i in n:
		mx += rx[i]
		my += ry[i]
	mx /= n
	my /= n
	var num: float = 0.0
	var dx: float = 0.0
	var dy: float = 0.0
	for i in n:
		num += (rx[i] - mx) * (ry[i] - my)
		dx += (rx[i] - mx) * (rx[i] - mx)
		dy += (ry[i] - my) * (ry[i] - my)
	if dx == 0.0 or dy == 0.0:
		return NAN
	return num / sqrt(dx * dy)


static func _ranks(values: Array) -> Array:
	var order: Array = range(values.size())
	order.sort_custom(func(i: int, j: int) -> bool: return values[i] < values[j])
	var ranks: Array = []
	ranks.resize(values.size())
	var k := 0
	while k < order.size():
		var m := k
		while m + 1 < order.size() and values[order[m + 1]] == values[order[k]]:
			m += 1
		var avg: float = (k + m) / 2.0 + 1.0
		for t in range(k, m + 1):
			ranks[order[t]] = avg
		k = m + 1
	return ranks
