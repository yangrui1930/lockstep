extends SceneTree
## Writes docs/levels/difficulty-report.md and docs/levels/difficulty.svg from
## the solver metrics of every level. Used by tools/levels.sh.

const Level = preload("res://scripts/core/level.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")
const LevelMetrics = preload("res://scripts/core/level_metrics.gd")

const OUT_DIR := "res://docs/levels"
const WORLD_COLORS := ["#39e6ff", "#7cff6b", "#d18cff", "#b8a6ff", "#ff3d7f"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var rows: Array = []
	for i in LevelLibrary.count():
		var lv: Level = LevelLibrary.get_level(i)
		var m: Dictionary = LevelMetrics.compute(lv)
		m["id"] = lv.id
		m["title"] = lv.title
		m["world"] = LevelLibrary.world_of(i)
		m["size"] = "%d×%d" % [lv.width, lv.height]
		m["mechanics"] = ", ".join(_mechanics(lv))
		rows.append(m)
	_write(OUT_DIR + "/difficulty-report.md", _markdown(rows))
	_write(OUT_DIR + "/difficulty.svg", _svg(rows))
	print("wrote %s (%d levels)" % [ProjectSettings.globalize_path(OUT_DIR + "/difficulty-report.md"), rows.size()])
	quit()


func _mechanics(lv: Level) -> PackedStringArray:
	var out: PackedStringArray = []
	if lv.has_tile(Level.Tile.DOOR):
		out.append("门")
	if lv.mirror:
		out.append("镜像")
	if lv.has_tile(Level.Tile.SWAP):
		out.append("交换")
	if lv.has_tile(Level.Tile.PIT):
		out.append("坑")
	if out.is_empty():
		out.append("墙")
	return out


func _markdown(rows: Array) -> String:
	var t := PackedStringArray()
	t.append("# 难度曲线报告")
	t.append("")
	t.append("由 `tools/levels.sh` 生成，不要手改。指标定义见 `scripts/core/level_metrics.gd`。")
	t.append("")
	t.append("**这些数字只说明可解、步数和搜索空间的大小，不说明好不好玩。** 难度分（score）是启发式公式：")
	t.append("`2.5×陷阱步 + 0.25×最优步数 + 0.3×log2(状态数) + 死局比例 − 0.5×log10(最优解个数)`。")
	t.append("\"陷阱步\"是最优解里贪心玩家（每步都让两个棋子离终点更近）不会选的步数，取所有最优解里最少的那个。")
	t.append("")
	t.append("![难度曲线](difficulty.svg)")
	t.append("")
	t.append("| 关卡 | 标题 | 机制 | 尺寸 | 最优步数 | 状态数 | 死局比例 | 分支数 | 陷阱步 | 最优解个数 | 难度分 |")
	t.append("|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|")
	for m in rows:
		t.append("| %s | %s | %s | %s | %d | %d | %.2f | %.2f | %d | %d | %.2f |" % [
			m["id"], m["title"], m["mechanics"], m["size"], m["par"], m["states"], m["dead_ratio"],
			m["branching"], m["traps"], m["solutions"], m["score"]])
	t.append("")
	t.append("## 每个世界")
	t.append("")
	t.append("| 世界 | 关数 | 难度分范围 | 最优步数范围 | 世界内难度分单调不降 |")
	t.append("|---|---:|---|---|---|")
	for w in LevelLibrary.WORLDS.size():
		var scores: Array = []
		var pars: Array = []
		for m in rows:
			if m["world"] == w:
				scores.append(m["score"])
				pars.append(m["par"])
		if scores.is_empty():
			continue
		var monotonic := true
		for k in range(1, scores.size()):
			if scores[k] < scores[k - 1]:
				monotonic = false
		t.append("| %d %s | %d | %.1f – %.1f | %d – %d | %s |" % [w + 1, LevelLibrary.WORLDS[w]["name"], scores.size(),
			scores.min(), scores.max(), pars.min(), pars.max(), "是" if monotonic else "否"])
	t.append("")
	return "\n".join(t)


func _svg(rows: Array) -> String:
	var w := 960.0
	var h := 360.0
	var left := 48.0
	var bottom := 40.0
	var top := 20.0
	var max_score := 1.0
	var max_par := 1.0
	for m in rows:
		max_score = maxf(max_score, m["score"])
		max_par = maxf(max_par, m["par"])
	var plot_w: float = w - left - 20.0
	var plot_h: float = h - top - bottom
	var bar_w: float = plot_w / maxf(1.0, rows.size())
	var s := PackedStringArray()
	s.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" font-family="sans-serif" font-size="11">' % [w, h, w, h])
	s.append('<rect width="100%%" height="100%%" fill="#0b0d1a"/>')
	for k in 5:
		var y: float = top + plot_h * k / 4.0
		s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#232a55"/>' % [left, y, w - 20.0, y])
		s.append('<text x="%.1f" y="%.1f" fill="#7d86b8" text-anchor="end">%.0f</text>' % [left - 6.0, y + 4.0, max_score * (4 - k) / 4.0])
	var par_points := PackedStringArray()
	for i in rows.size():
		var m: Dictionary = rows[i]
		var x: float = left + bar_w * i
		var bh: float = plot_h * m["score"] / max_score
		s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="0.85"><title>%s %s: score %.2f, par %d</title></rect>' % [
			x + 2.0, top + plot_h - bh, bar_w - 4.0, bh, WORLD_COLORS[m["world"] % WORLD_COLORS.size()], m["id"], m["title"], m["score"], m["par"]])
		par_points.append("%.1f,%.1f" % [x + bar_w * 0.5, top + plot_h - plot_h * m["par"] / max_par])
		if i % 2 == 0 or rows.size() <= 20:
			s.append('<text x="%.1f" y="%.1f" fill="#7d86b8" text-anchor="middle">%s</text>' % [x + bar_w * 0.5, h - bottom + 16.0, m["id"]])
	s.append('<polyline points="%s" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-dasharray="4 3"/>' % " ".join(par_points))
	s.append('<text x="%.1f" y="%.1f" fill="#e8ecff">bars: difficulty score (left axis), colored by world · dashed line: optimal moves (max %d)</text>' % [left, h - 6.0, max_par])
	s.append('</svg>')
	return "\n".join(s)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
