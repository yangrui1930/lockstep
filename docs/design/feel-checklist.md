# 手感清单

Agent 感受不到手感，所以每一项都落到"程序能检查的事实"上。`tests/feel_checks.gd`（`tools/check.sh` 第 7 步）在真实游戏场景里按键、逐帧采样，验证下表。

**这只证明这些效果存在、按设计触发，不证明手感好。** 时长、幅度都是 `scenes/game/game.gd` 顶部的 `@export` 数值，等真人试玩后再调。

| 项目 | 实现 | 程序证据 | 状态 |
|---|---|---|---|
| 移动有补间，不瞬移 | `_animate_piece`：`move_time` 0.10 s | 移动途中采样到棋子位于两格之间；结束时精确落在目标格 | ✅ |
| 落地回弹 | 落地时按移动方向挤压（`land_squash` 0.80）再弹回 | 移动途中棋子 `scale` 偏离 1 | ✅ |
| 撞墙有反馈 | 向墙推进 `bump_distance` 再弹回，迸出火花 | 被挡的棋子位置先偏离再回到原格；全挡住的一步不计步数 | ✅ |
| 撤销无延迟 | `_do` 先结束正在播的动画，再直接摆到新位置 | 按 Z 的同一帧棋子就在格子中心、没有动画在跑；动画中途按 Z 也一样 | ✅ |
| 重来无延迟 | 同上，外加一次闪光 | 按 R 的同一帧回到起点 | ✅ |
| 过关粒子 | `_celebrate`：两个终点各一团 `CPUParticles2D`，棋子跳一下 | 过关后棋盘下至少 2 个粒子节点 | ✅ |
| 掉坑震屏 | `shake_fall` 6 px，棋子旋转缩小后在出发点重生 | 掉坑当帧 `_shake > 0`；之后棋子在出发点 | ✅ |
| 无效一步强震屏 | `shake_fail` 12 px，棋子弹回 | 无效一步当帧震幅 ≥ `shake_fail` 的一半；不计步数 | ✅ |
| 每个动作都有音效 | `Audio.play`：move / bump / undo / restart / fall / respawn / swap / plate / door_open / door_close / fail / win，菜单 ui_move / ui_select / ui_back | 每个动作都触发了对应的 `Audio.played` 信号；`tests/unit/test_sound_names.gd` 保证代码里用到的每个名字都有 WAV、每个 WAV 都被用到 | ✅ |
| 按住连续移动 | `repeat_delay` 0.22 s 后每 `repeat_interval` 0.085 s 一步 | 代码审查（没有自动测试） | ✅（未自动化） |
| 音频不爆音、无直流、循环无缝 | `tools/gen/audio.py` 响度归一 | `tools/gen/audio_report.py`：0 个问题；频谱图逐张看过 | ✅ |

## 验证过程中发现的问题

- 测试第一次就全部通过，于是做了变异测试：去掉过关粒子、无效一步的震屏、撤销音效，三项分别失败，说明检查是真的在测。
