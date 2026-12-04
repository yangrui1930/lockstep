extends SceneTree
## Reads the local play log and compares how players actually did with the
## difficulty score, to guide reordering levels. Used by tools/playlog.sh:
##   godot --headless --path . -s res://scripts/dev/playlog_report.gd -- [--log=path] [--out=path]
## Default log: user://playlog.jsonl (the same file the game writes on desktop).
## Default output: tmp/playtest-report.md.

const CliArgs = preload("res://scripts/core/cli_args.gd")
const Level = preload("res://scripts/core/level.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const LevelMetrics = preload("res://scripts/core/level_metrics.gd")
const PlayLog = preload("res://scripts/core/play_log.gd")

## A level is flagged when its rank by time-to-solve within its world differs
## from its position (which follows the difficulty score) by at least this much.
const RANK_GAP := 3


func _initialize() -> void:
	var args: Dictionary = CliArgs.parse(OS.get_cmdline_user_args())
	var log_path: String = args.get("log", "user://playlog.jsonl")
	var out_path: String = args.get("out", ProjectSettings.globalize_path("res://tmp/playtest-report.md"))
	if not FileAccess.file_exists(log_path):
		print("no play log at %s (play the desktop build first)" % ProjectSettings.globalize_path(log_path))
		quit(1)
		return
	var entries: Array[Dictionary] = PlayLog.parse_lines(FileAccess.get_file_as_string(log_path))
	var stats: Dictionary = PlayLog.summarize(entries)
	var md: String = _markdown(entries, stats, ProjectSettings.globalize_path(log_path))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(md)
	f.close()
	print("%d attempts on %d levels -> %s" % [entries.size(), stats.size(), out_path])
	quit()


func _markdown(entries: Array[Dictionary], stats: Dictionary, log_path: String) -> String:
	var lines: PackedStringArray = [
		"# 试玩报告",
		"",
		"由 `tools/playlog.sh` 从本地试玩记录生成（`%s`，%d 次尝试）。" % [log_path, entries.size()],
		"",
		"\"用时\"和\"尝试\"只算到第一次通关为止；之后重玩的次数记在\"重玩\"。死局 = 走进了再也赢不了的状态的次数。",
		"",
		"| 关卡 | 难度分 | par | 尝试 | 用时 (s) | 首次通关步数 | 走的步数 | 撤销 | 重来 | 提示 | 死局 | 重玩 | 状态 |",
		"|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|",
	]
	var scores: Array = []
	var times: Array = []
	var per_world: Dictionary = {}
	for i in LevelLibrary.count():
		var lv: Level = LevelLibrary.get_level(i)
		var score: float = LevelMetrics.score(LevelMetrics.compute(lv))
		if not stats.has(lv.id):
			lines.append("| %s | %.1f | %d | | | | | | | | | | 没玩到 |" % [lv.id, score, lv.par])
			continue
		var s: Dictionary = stats[lv.id]
		var status: String = "通过" if s["solved"] else "**没通过**"
		if s["solved"] and s["first_moves"] <= lv.par and s["hints"] == 0:
			status = "最优"
		lines.append("| %s | %.1f | %d | %d | %.0f | %s | %d | %d | %d | %d | %d | %d | %s |" % [
			lv.id, score, lv.par, s["attempts"], s["seconds"],
			str(s["first_moves"]) if s["solved"] else "", s["steps"], s["undos"],
			s["restarts"], s["hints"], s["dead"], s["replays"], status])
		if s["solved"]:
			scores.append(score)
			times.append(s["seconds"])
			var w: int = LevelLibrary.world_of(i)
			if not per_world.has(w):
				per_world[w] = []
			per_world[w].append({"id": lv.id, "pos": per_world[w].size(), "score": score, "seconds": s["seconds"], "hints": s["hints"]})

	lines.append("")
	lines.append("## 难度分和实际用时是否一致")
	lines.append("")
	lines.append("Spearman 等级相关：1 = 难度分的顺序和用时顺序完全一致，0 = 无关。样本少于 3 关时不计算。")
	lines.append("")
	lines.append("- 全部已通关的关：%s（%d 关）" % [_fmt(PlayLog.spearman(scores, times)), scores.size()])
	var flagged: PackedStringArray = []
	for w in per_world:
		var rows: Array = per_world[w]
		var ws: Array = rows.map(func(r: Dictionary) -> float: return r["score"])
		var wt: Array = rows.map(func(r: Dictionary) -> float: return r["seconds"])
		lines.append("- 世界 %d：%s（%d 关）" % [w + 1, _fmt(PlayLog.spearman(ws, wt)), rows.size()])
		var by_time: Array = rows.duplicate()
		by_time.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["seconds"] < y["seconds"])
		for rank in by_time.size():
			var r: Dictionary = by_time[rank]
			var gap: int = rank - int(r["pos"])
			if gap >= RANK_GAP:
				flagged.append("- %s 比预想的难：在本世界排第 %d，用时排第 %d（%.0f 秒）" % [r["id"], r["pos"] + 1, rank + 1, r["seconds"]])
			elif gap <= -RANK_GAP:
				flagged.append("- %s 比预想的简单：在本世界排第 %d，用时排第 %d（%.0f 秒）" % [r["id"], r["pos"] + 1, rank + 1, r["seconds"]])
	lines.append("")
	lines.append("## 需要关注的关")
	lines.append("")
	for id in stats:
		var s: Dictionary = stats[id]
		if not s["solved"]:
			flagged.append("- %s 没通过（%d 次尝试，%.0f 秒）" % [id, s["attempts"], s["seconds"]])
		elif s["hints"] > 0:
			flagged.append("- %s 用了 %d 次提示" % [id, s["hints"]])
	if flagged.is_empty():
		lines.append("没有。")
	else:
		lines.append_array(flagged)
	lines.append("")
	return "\n".join(lines)


func _fmt(v: float) -> String:
	return "样本不足" if is_nan(v) else "%.2f" % v
