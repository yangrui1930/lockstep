# Agent 错误记录

每个错误记一行。同一类错误第二次出现时，把对应规则写进 [AGENTS.md](../../AGENTS.md)，并在"处理"一栏注明。

| 日期 | 现象 | 原因 | 处理 |
|---|---|---|---|
| 2026-12-05 | 回放脚本报 `Identifier not found: Progress`，游戏场景脚本编译失败 | 在 `-s` 运行的 SceneTree 脚本顶部 `preload` 了游戏场景；preload 在脚本解析时就编译依赖，这时 autoload 还没注册。冒烟测试用运行时 `load()`，所以没暴露 | 改成在运行时 `load()`，并在脚本里写注释说明。第一次出现，暂不写进 AGENTS.md |
| 2026-12-05 | 手搭的 1-4、4-1 第一版无解 | 凭想象搭关卡，没先跑求解器 | 改由搜索器提议、求解器裁决（决策 0004）。之后手搭的演示关都先跑 `scripts/dev/solve.gd` |
| 2026-12-05 | `shoot_levels` 报 "Parent node is busy" | 在 autoload 的 `_ready` 里同步切换场景，这时场景树还在添加节点 | 先 `await process_frame` 再切。第一次 |
| 2026-12-05 | 过关后按 Enter 报 `set_input_as_handled` 空引用 | 在 `_unhandled_input` 里调用 `reload_current_scene()`，场景被立即移除，后面一行再访问视口 | 先标记输入已处理，再 `call_deferred` 换场景。**第二次出现"在回调里同步换场景"**，规则已写进 AGENTS.md |
| 2026-12-05 | `--solve` 截图时把脚本通关写进了真实存档 | 调试参数复用了正常的通关流程，没想到它会落盘 | 删掉那个存档文件；`--solve` 设 `Progress.persist = false`。测试和调试入口都要显式关掉存档 |
| 2026-12-05 | `--level=` 参数不生效 | DevTools autoload 先于 Progress 执行 `_ready`，设好的值被 Progress 覆盖 | 延后赋值。autoload 之间的初始化顺序要当心 |
