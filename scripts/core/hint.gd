extends RefCounted
## Hints and dead-end detection from the solver's full state graph
## (Solver.explore): every reachable (a, b) state knows its distance to the goal.
## The hint is a move that gets one step closer; a state with no way to the goal
## is a dead end (the player must undo or restart).

const Level = preload("res://scripts/core/level.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Solver = preload("res://scripts/core/solver.gd")

var level: Level
var graph: Solver.Graph


func _init(p_level: Level) -> void:
	level = p_level
	graph = Solver.explore(level)


## Moves left to win from (a, b) with perfect play; -1 if the goal can't be reached.
func distance(a: int, b: int) -> int:
	var s: int = a * graph.n + b
	if s < 0 or s >= graph.dist_to_goal.size():
		return -1
	return graph.dist_to_goal[s]


func is_dead_end(a: int, b: int) -> bool:
	return distance(a, b) < 0


## A direction (Level.UP ...) that brings (a, b) one move closer to winning;
## -1 when already won or in a dead end. Ties go to the lowest direction index,
## so the hint is deterministic.
func next_move(a: int, b: int) -> int:
	var dist: int = distance(a, b)
	if dist <= 0:
		return -1
	for d in 4:
		var r: Rules.StepResult = Rules.step(level, a, b, d)
		if r.changed() and distance(r.after_a, r.after_b) == dist - 1:
			return d
	return -1
