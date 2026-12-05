# AGENTS.md — Lockstep

给在本仓库工作的 AI Agent（Claude Code、Codex 等）看的项目说明，是本项目的权威规则。人类读者先看 [README.md](README.md)。

## 项目是什么

Lockstep（工作名）是一款网格解谜游戏：一套方向键同时控制两个棋子，两个都到达各自的终点才算过关。墙只挡住撞上去的那个棋子，另一个照常移动。

这个项目同时是一次实验：**Agent 独立完成整款游戏**，检验 Agent 能独立做到什么程度。

- **Agent 同时是 1P 和 2P**：创意、设计、代码、美术、音效音乐、关卡、测试、打包、文档都由 Agent 完成。设计决定由 Agent 自己做，写进 [docs/decisions/](docs/decisions/)，不推给用户。
- **用户只做两件事**：批准对外操作（推送之外的下载、发布等，见"规则"）；最后作为外部玩家试玩打分。
- Agent 感受不到手感，**就靠程序证明**：求解器证明每关可解并给出最优步数；端到端回放证明真实场景能通关；截图逐张亲自看；手感清单逐项核对。这些只能证明"能玩、不出错、难度有梯度"，好不好玩要等有人玩过才知道，写文档和汇报时不要夸大。

文档入口：

- 游戏设计：[docs/design/GDD.md](docs/design/GDD.md)
- 任务卡：[backlog.md](backlog.md)
- 决策记录：[docs/decisions/](docs/decisions/)
- 开发日志：[docs/devlog/](docs/devlog/)
- Agent 卡住或需要用户的地方：[docs/process/autonomy-log.md](docs/process/autonomy-log.md)（本项目的重要产出，遇到就记）
- Agent 犯过的错：[docs/process/agent-mistakes.md](docs/process/agent-mistakes.md)

## 环境

- 引擎 **Godot 4.7**（本机 4.7.2.stable，`/Applications/Godot.app`），只用 **GDScript**。
- 2D；渲染器 GL Compatibility（兼顾 Web 导出）；基准分辨率 1280×720，stretch mode `canvas_items`，aspect `expand`。
- `tools/_godot.sh` 按 `$GODOT` → PATH 里的 `godot` → `/Applications/Godot.app` 的顺序找引擎。
- Python 3.14 只有标准库（没有 numpy）。素材生成脚本只用标准库。
- 用户的 shell 是 zsh：grep 的 `--include` 参数要加引号，没有 `PIPESTATUS`；macOS 自带 bash 是 3.2（`tools/*.sh` 要兼容 3.2：没有关联数组、没有 `mapfile`）。

## 常用命令（在仓库根目录运行）

| 命令 | 作用 |
|---|---|
| `tools/check.sh` | **交付前必跑**：导入 → 无窗口跑主场景 → 每个场景冒烟 → 单元测试 → 全部关卡的求解校验 → 全部关卡的端到端回放。任何脚本错误都会让它失败 |
| `tools/test.sh [--filter=名字]` | 只跑单元测试 |
| `tools/levels.sh` | 用求解器重算每关最优步数和难度指标，写回关卡文件的 `par`，生成 `docs/levels/difficulty-report.md` |
| `tools/screenshot.sh [输出.png] [游戏参数]` | 开窗口运行、截一张图、自动退出，打印 PNG 路径 |
| `tools/shoot_levels.sh` | 开窗口逐关截图到 `tmp/screenshots/levels/` |
| `tools/run.sh [游戏参数]` | 开窗口运行游戏 |
| `tools/ios_sim.sh [--install]` | 导出 iOS 的 Xcode 工程，编译模拟器版；`--install` 装进已启动的模拟器并自检第一世界（决策 0009） |
| `tools/api-docs.sh` | 把本机 Godot 的完整 API 参考导出到 `tmp/godot-api/`（XML） |

游戏参数由 `scripts/autoload/dev_tools.gd` 处理：`--scene=res://...tscn` 从指定场景启动；`--level=1-3` 直接进入某关；`--screenshot=路径`、`--screenshot-delay=帧数` 截图。新增调试参数也加在那里。

无窗口（`--headless`）模式下视口是 1280×1280，不是 1280×720。和屏幕尺寸、布局有关的验证（截图）要开窗口做；`screenshot.sh`、`shoot_levels.sh`、`run.sh` 会在用户屏幕上弹出窗口。

## 目录约定

```
scenes/<功能>/       场景和它的脚本放一起：scenes/game/game.tscn + game.gd
scripts/core/        纯逻辑（extends RefCounted，不依赖节点和场景树），必须有单元测试
scripts/autoload/    全局单例，尽量少
data/levels/         关卡文本文件（格式见 docs/design/level-format.md）
assets/              audio/ 等；全部素材由程序生成，生成脚本在 tools/gen/，登记在 assets/CREDITS.md
tests/unit/          test_*.gd；基类 tests/test_case.gd，运行器 tests/run_tests.gd
tests/               另有 smoke_scenes.gd（场景冒烟）、verify_levels.gd（求解校验）、replay_levels.gd（端到端回放）
tools/               命令行脚本和生成器（有 .gdignore，Godot 不扫描）
docs/                设计、决策、开发日志、关卡报告、过程记录（有 .gdignore）
tmp/                 本地输出，不提交（有 .gdignore）
```

## 代码约定

- 遵循 Godot 官方 GDScript 风格指南：文件和目录 snake_case，`class_name` PascalCase，tab 缩进。
- 处处写静态类型：`var speed: float = 200.0`、`func step(dir: Vector2i) -> StepResult:`。
- 信号名用过去式（`moved`、`level_won`）；`moved.connect(_on_moved)` 连接，`moved.emit()` 发出。
- **游戏规则只有一份实现：`scripts/core/` 里的纯逻辑类。** 求解器、游戏场景、回放测试都调用它。节点脚本只管输入、表现，以及把两者接起来。
- `tests/` 和 `tools/` 里被 `-s` 直接运行的脚本，用 `preload` 引用核心类，不依赖 `class_name` 全局缓存（新克隆的仓库第一次运行时缓存还不存在）。但**只能 preload 不依赖 autoload 的纯逻辑类**；场景脚本、`scripts/ui/ui.gd` 这类用到 Progress/Audio 的，要在运行时 `load()`（preload 在 autoload 注册前就编译，会报 Identifier not found，见 agent-mistakes）。
- 可调数值用 `@export` 暴露或放进常量集中定义，不要散落魔法数字。
- 界面文字一律 `tr("English text")`（静态函数里用 `TranslationServer.translate()`），同时在 `data/i18n/zh.txt` 补中文；`tests/unit/test_i18n.gd` 会抓漏译和过期条目。测试里断言英文文字前先 `TranslationServer.set_locale("en")`（决策 0007）。
- 不要过早抽象：没有第二个用例之前，不写通用框架、管理器或 ECS。

## Godot 3 → 4：最常见的错误来源

本项目只用 Godot 4 API。训练数据里有大量 Godot 3 代码，写之前对照：

| Godot 3（不要用） | Godot 4（用这个） |
|---|---|
| `export var` / `onready var` / `tool` | `@export var` / `@onready var` / `@tool` |
| `yield(obj, "signal")` | `await obj.signal` |
| `connect("pressed", self, "_on_pressed")` | `pressed.connect(_on_pressed)` |
| `emit_signal("died")` | `died.emit()` |
| `scene.instance()` | `scene.instantiate()` |
| `get_tree().change_scene(path)` | `get_tree().change_scene_to_file(path)` |
| `setget` | `var hp: int: set = _set_hp`，或内联 `set(value):` |
| `Tween` 节点 | `create_tween()` |
| `update()`（请求重绘） | `queue_redraw()` |
| `rand_range()` / `stepify()` / `deg2rad()` | `randf_range()` / `snapped()` / `deg_to_rad()` |
| `OS.get_ticks_msec()` | `Time.get_ticks_msec()` |
| `File` / `Directory` | `FileAccess.open()` / `DirAccess.open()` |
| `PoolStringArray` 等 | `PackedStringArray` 等 |
| `BUTTON_LEFT` / `scancode` | `MOUSE_BUTTON_LEFT` / `keycode`、`physical_keycode` |

**不确定某个类、方法、属性在 4.7 里是否存在或签名如何时，先查，不要猜**：跑一次 `tools/api-docs.sh`，再 `grep -rn 'name="方法名"' tmp/godot-api`，或直接读 `tmp/godot-api/doc/classes/<类名>.xml`。

## 场景和资源文件（.tscn / .tres）

- 它们是文本，可以直接改。但不要编造或改动 `uid://`；新增 `ext_resource` 的 id 用不冲突的字符串；改完跑 `tools/check.sh` 确认能加载。
- 本项目倾向于在脚本里搭节点（`_ready()` 里 `add_child`），`.tscn` 只放根节点和少量固定子节点，避免手写大段场景文本。
- `.godot/` 是缓存，不提交；`*.import` 和 `*.uid` 要提交。
- 改 `project.godot` 里的设置：写一个临时的无窗口脚本（`extends SceneTree`），调用 `ProjectSettings.set_setting(...)` 和 `ProjectSettings.save()`，让 Godot 自己写，再看 `git diff` 确认只改了预期的部分。代码新建的 `InputEventKey` 默认 `device = 16`，要设成 `-1`。
- **换场景一律延后**：`change_scene_to_file`、`reload_current_scene` 用 `.call_deferred()`（或 `scripts/ui/ui.gd` 的 `UI.go()`）。在 `_ready`、输入回调、信号回调里同步换场景，会碰到"父节点忙"或当前节点已被移除（见 agent-mistakes）。
- 测试和调试入口（回放、`--solve` 等）必须设 `Progress.persist = false`，或同时改 `save_path` 和 `play_log_path`（`--save-path=`、`--playlog-path=`），不能写玩家的存档和试玩记录。加了新的用户数据文件，就要回头检查每个测试入口。
- 测试或回放里用代码合成按键事件时，同样把 `device` 设成 `-1`，并同时设 `keycode` 和 `physical_keycode`。

## 工作方式

Agent 自己当 1P 和 2P，不用每张卡等用户确认：

1. 从 [backlog.md](backlog.md) 的一张任务卡开始；没有就自己写（目标、验收标准、不做什么）。
2. 小步实现；纯逻辑先写测试。
3. 自验：`tools/check.sh` 通过；画面有变化的，截图并用 Read 工具亲自看图。
4. 自己验收：对照卡上的验收标准逐条核对，结果写在卡上。
5. 提交到 `main` 并推送；在 `docs/devlog/<当天日期>.md` 记几行；重要取舍加决策记录。
6. 卡住、需要用户、或做不到的事，当场记进 [autonomy-log](docs/process/autonomy-log.md)。

每个里程碑结束时：提交并推送；用几张截图和一句总结向用户汇报（不需要用户回复），然后接着做下一个里程碑。

## 规则

- 不引入第三方插件（`addons/`），不下载素材、字体或任何文件。素材全部用代码生成。唯一例外是用户批准的中文字体 Noto Sans SC（决策 0007）：改了 zh.txt 就要重跑 `tools/gen/subset_font.py`。
- **以下事项先问用户**：下载 Godot 导出模板（先查清来源和大小）；任何其他下载；引入第三方插件；发布到 itch.io 等对外发布。
- 提交信息和 MR 描述不写 AI 署名：不加 `Co-Authored-By`、`Generated with` 之类的行。
- 大于 5 MB 的二进制文件提交前先评估（可能要用 Git LFS），记进决策记录。
- 同一类错误第二次出现：在 [agent-mistakes.md](docs/process/agent-mistakes.md) 记一条，并把对应规则写进本文件。
- 不要改 `/Users/yangrui/WorkMyself/player-two`：工具链是从那里拷来的，另有会话在用它。
