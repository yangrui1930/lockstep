extends RefCounted
## Breadth-first search over (a, b) states. Proves a level solvable, finds the
## optimal number of moves and one optimal solution, and measures the state graph
## for the difficulty report.

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")


class Solution:
	extends RefCounted
	var solvable: bool = false
	## Optimal number of moves; -1 if unsolvable.
	var moves: int = -1
	## One optimal solution as direction indices (Level.UP ...).
	var path: PackedByteArray = PackedByteArray()
	## States reachable from the start.
	var reachable: int = 0


## Full exploration of the reachable state graph, for metrics.
class Graph:
	extends RefCounted
	var n: int = 0
	var start: int = 0
	## Reachable states in BFS order.
	var states: PackedInt32Array = PackedInt32Array()
	## depth[state] from the start, -1 if unreachable.
	var depth: PackedInt32Array = PackedInt32Array()
	## successors[k*4 + d] = state after move d from states[k] (same state if nothing changed or invalid).
	var successors: PackedInt32Array = PackedInt32Array()
	## dist_to_goal[state], -1 if the goal can't be reached from there (a dead end).
	var dist_to_goal: PackedInt32Array = PackedInt32Array()
	var goal_states: PackedInt32Array = PackedInt32Array()


static func solve(level: Level) -> Solution:
	var sol := Solution.new()
	var n: int = level.cell_count()
	var total: int = n * n
	var start: int = level.start_a * n + level.start_b
	var prev := PackedInt32Array()
	prev.resize(total)
	prev.fill(-2)
	var prev_dir := PackedByteArray()
	prev_dir.resize(total)
	var queue := PackedInt32Array([start])
	prev[start] = -1
	var head := 0
	var found := -1
	if Rules.is_won(level, level.start_a, level.start_b):
		found = start
	while head < queue.size() and found < 0:
		var s: int = queue[head]
		head += 1
		var a: int = s / n
		var b: int = s % n
		for d in 4:
			var r: Rules.StepResult = Rules.step(level, a, b, d)
			if not r.changed():
				continue
			var t: int = r.after_a * n + r.after_b
			if prev[t] != -2:
				continue
			prev[t] = s
			prev_dir[t] = d
			queue.append(t)
			if r.won:
				found = t
				break
	sol.reachable = queue.size()
	if found < 0:
		return sol
	var reversed := PackedByteArray()
	var cur: int = found
	while prev[cur] != -1:
		reversed.append(prev_dir[cur])
		cur = prev[cur]
	reversed.reverse()
	sol.solvable = true
	sol.path = reversed
	sol.moves = reversed.size()
	return sol


static func explore(level: Level) -> Graph:
	var g := Graph.new()
	var n: int = level.cell_count()
	g.n = n
	var total: int = n * n
	g.start = level.start_a * n + level.start_b
	g.depth.resize(total)
	g.depth.fill(-1)
	g.depth[g.start] = 0
	g.states.append(g.start)
	var head := 0
	while head < g.states.size():
		var s: int = g.states[head]
		head += 1
		var a: int = s / n
		var b: int = s % n
		if Rules.is_won(level, a, b):
			g.goal_states.append(s)
		for d in 4:
			var r: Rules.StepResult = Rules.step(level, a, b, d)
			var t: int = r.after_a * n + r.after_b if r.changed() else s
			g.successors.append(t)
			if g.depth[t] == -1:
				g.depth[t] = g.depth[s] + 1
				g.states.append(t)
	# Reverse BFS from the goal states over the explored edges.
	var index_of := {}
	for k in g.states.size():
		index_of[g.states[k]] = k
	var preds: Array = []
	preds.resize(g.states.size())
	for k in g.states.size():
		preds[k] = PackedInt32Array()
	for k in g.states.size():
		for d in 4:
			var t: int = g.successors[k * 4 + d]
			if t != g.states[k]:
				var tk: int = index_of[t]
				preds[tk].append(k)
	g.dist_to_goal.resize(total)
	g.dist_to_goal.fill(-1)
	var queue := PackedInt32Array()
	for s in g.goal_states:
		g.dist_to_goal[s] = 0
		queue.append(index_of[s])
	head = 0
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		var s: int = g.states[k]
		for pk in preds[k]:
			var p: int = g.states[pk]
			if g.dist_to_goal[p] == -1:
				g.dist_to_goal[p] = g.dist_to_goal[s] + 1
				queue.append(pk)
	return g


## Replays `moves` from the start; returns true if the last move wins.
static func check_solution(level: Level, moves: PackedByteArray) -> bool:
	var a: int = level.start_a
	var b: int = level.start_b
	for d in moves:
		var r: Rules.StepResult = Rules.step(level, a, b, d)
		a = r.after_a
		b = r.after_b
	return Rules.is_won(level, a, b)
