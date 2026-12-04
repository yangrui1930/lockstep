extends RefCounted
## Difficulty metrics for one level, computed from the full state graph.
## Used by the difficulty report (scripts/dev/level_report.gd). The same formula
## is mirrored in tools/gen/levelgen.py, which only proposes levels.
##
##   par         optimal number of moves
##   states      states reachable from the start
##   dead_ratio  share of reachable states from which the goal can't be reached
##   branching   average number of distinct next states (out of 4 keys)
##   traps       fewest moves a greedy player would NOT pick, over all optimal
##               solutions (greedy = the move that brings both pieces closest to
##               their goals, by Manhattan distance)
##   solutions   number of distinct optimal move sequences
##   score       heuristic: 2.5*traps + 0.25*par + 0.3*log2(states)
##               + 1.0*dead_ratio - 0.5*log10(solutions)

const Level = preload("res://scripts/core/level.gd")
const Solver = preload("res://scripts/core/solver.gd")


static func compute(level: Level) -> Dictionary:
	var g: Solver.Graph = Solver.explore(level)
	var n: int = g.n
	var par: int = g.dist_to_goal[g.start]
	var dead := 0
	var branch_total := 0
	var branch_states := 0
	var index_of := {}
	for k in g.states.size():
		index_of[g.states[k]] = k
	for k in g.states.size():
		var s: int = g.states[k]
		if g.dist_to_goal[s] == -1:
			dead += 1
		if g.dist_to_goal[s] == 0:
			continue
		var distinct := {}
		for d in 4:
			var t: int = g.successors[k * 4 + d]
			if t != s:
				distinct[t] = true
		branch_total += distinct.size()
		branch_states += 1
	var result := {
		"par": par,
		"states": g.states.size(),
		"dead_ratio": float(dead) / g.states.size(),
		"branching": float(branch_total) / maxi(1, branch_states),
		"traps": -1,
		"solutions": 0,
		"score": 0.0,
	}
	if par < 0:
		return result
	# Walk solvable states in order of distance to the goal (closest first).
	var by_dist: Array = []
	for s in g.states:
		if g.dist_to_goal[s] >= 0:
			by_dist.append(s)
	by_dist.sort_custom(func(x: int, y: int) -> bool: return g.dist_to_goal[x] < g.dist_to_goal[y])
	var trap := {}
	var sols := {}
	for s in by_dist:
		if g.dist_to_goal[s] == 0:
			trap[s] = 0
			sols[s] = 1
			continue
		var k: int = index_of[s]
		var best_h := 1 << 30
		for d in 4:
			var t: int = g.successors[k * 4 + d]
			if t != s:
				best_h = mini(best_h, _h(level, t, n))
		var best_trap := 1 << 30
		var count := 0
		for d in 4:
			var t: int = g.successors[k * 4 + d]
			if t == s or g.dist_to_goal[t] != g.dist_to_goal[s] - 1:
				continue
			var greedy: bool = _h(level, t, n) == best_h
			best_trap = mini(best_trap, trap[t] + (0 if greedy else 1))
			count += sols[t]
		trap[s] = best_trap
		sols[s] = count
	result["traps"] = trap[g.start]
	result["solutions"] = sols[g.start]
	result["score"] = score(result)
	return result


static func score(m: Dictionary) -> float:
	var v: float = 2.5 * m["traps"] + 0.25 * m["par"] + 0.3 * log(float(m["states"])) / log(2.0) \
		+ 1.0 * m["dead_ratio"] - 0.5 * log(float(m["solutions"])) / log(10.0)
	return snappedf(v, 0.01)


static func _h(level: Level, state: int, n: int) -> int:
	var a: Vector2i = level.pos_of(state / n)
	var b: Vector2i = level.pos_of(state % n)
	var ga: Vector2i = level.pos_of(level.goal_a)
	var gb: Vector2i = level.pos_of(level.goal_b)
	return absi(a.x - ga.x) + absi(a.y - ga.y) + absi(b.x - gb.x) + absi(b.y - gb.y)
