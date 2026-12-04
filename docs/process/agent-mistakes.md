# Agent 错误记录

每个错误记一行。同一类错误第二次出现时，把对应规则写进 [AGENTS.md](../../AGENTS.md)，并在"处理"一栏注明。

| 日期 | 现象 | 原因 | 处理 |
|---|---|---|---|
| 2026-12-05 | 回放脚本报 `Identifier not found: Progress`，游戏场景脚本编译失败 | 在 `-s` 运行的 SceneTree 脚本顶部 `preload` 了游戏场景；preload 在脚本解析时就编译依赖，这时 autoload 还没注册。冒烟测试用运行时 `load()`，所以没暴露 | 改成在运行时 `load()`，并在脚本里写注释说明。第一次出现，暂不写进 AGENTS.md |
