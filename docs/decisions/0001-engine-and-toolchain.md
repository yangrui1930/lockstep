# 0001 Godot 4.7 + GDScript，复用 player-two 的工具链

- 日期：2026-12-05
- 状态：已采纳

## 背景

本项目要检验 Agent 独立完成一款游戏的能力。用户已在 player-two 项目里验证过一套 Godot 4.7 工具链（无窗口检查、极简测试运行器、截图脚本、API 文档导出），并要求直接复用。

## 决定

- 引擎 Godot 4.7.2，只用 GDScript，2D，GL Compatibility 渲染器（Web 导出需要）。
- 从 player-two 拷贝 `tools/` 下的六个脚本、`tests/` 下的运行器和基类、`cli_args.gd`、`dev_tools.gd`、`.gitignore` 等配置文件，按本项目需要扩展，不回改 player-two。
- 测试仍用自带的极简运行器（player-two 的 0002 决策），不引入 GUT / gdUnit4。
- 规则文件：`AGENTS.md` 为权威，`CLAUDE.md` 只引用它。与 player-two 不同的是，本项目 Agent 同时担任 1P 和 2P。

## 考虑过的方案

- 从零搭工具链：重复劳动，而且 player-two 的坑（headless 视口尺寸、Logger 接错误、InputEventKey 的 device）已经踩过。

## 影响

- 开局即有 `tools/check.sh` 这道关；后续在它上面加关卡求解校验和端到端回放。
- 两个项目的工具链会分叉。若 player-two 修了工具链的 bug，需要手工同步。
