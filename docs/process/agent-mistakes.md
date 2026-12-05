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
| 2026-12-05 | 菜单流程测试把一次脚本通关写进了真实的试玩记录 `playlog.jsonl` | 新增试玩记录时，测试只改了存档路径，没改记录路径（同类第二次：测试入口写了玩家数据） | 删掉那行记录；测试改用自己的记录文件并检查它；AGENTS.md 的规则扩展到"所有用户数据文件"，新增数据文件时回查每个测试入口 |
| 2026-12-05 | 导出 Windows 时 Godot 把 `build/web/` 里的 PNG 当成项目素材导入了 | `build/` 在项目目录里，却没有 `.gdignore`（`tmp/`、`docs/`、`tools/` 都有），导出产物可能被打进下一次的包 | 加 `build/.gdignore`，`tools/export.sh` 每次运行都会重建它。查过之前的 macOS 和网页包，pck 大小和这次完全一样，没有混进东西。第一次 |
| 2026-12-05 | 手感检查报 `Identifier not found: Audio`，触屏检查全部失败 | 在 `-s` 运行的测试脚本顶部 `preload` 了 `ui.gd`，它用到 Audio autoload。**和第一条同类，第二次出现** | 改成运行时 `load()`；规则已写进 AGENTS.md：`-s` 脚本只能 preload 不依赖 autoload 的纯逻辑类 |
| 2026-12-05 | 合成的短拖动被当成一次滑动 | 无窗口模式下窗口很小，输入事件从窗口坐标拉伸到视口时放大了 20 倍，11 像素变成两百多像素 | 测试里先用 `root.get_final_transform()` 把视口坐标换算成窗口坐标。第一次 |
| 2026-12-05 | Android 上状态栏没隐藏，左边留一条黑边 | 启动时按存档的"全屏：关"把窗口切回窗口模式，退出了沉浸式全屏 | 手机上不切换窗口模式，也隐藏全屏开关。模拟器截图才发现，单元测试测不到。第一次 |
