# Tandem Steps

（工作名 Lockstep，发布名见[决策 0005](docs/decisions/0005-release-name.md)）

一套方向键同时控制两个棋子的网格解谜游戏。墙只挡住撞上去的那个棋子，另一个照常走。两个都到达各自的终点才算过关。5 个世界、40 关：墙、压力板和门、镜像、交换格、坑。

这是一次实验：**整款游戏由 AI Agent 独立完成**，包括设计、代码、关卡、美术、音效音乐、测试和打包。人类只负责批准对外操作和最后试玩。

**在线试玩**：https://xwting.cn/tandem-steps/play/ （需要键盘；发布记录见 [docs/release/releases.md](docs/release/releases.md)）

**下载**：[GitHub Releases](https://github.com/yangrui1930/lockstep/releases)（Windows、macOS、Linux、Android、网页版）；国内访问 https://xwting.cn/tandem-steps/ 可能更快。

## 怎么玩

- 方向键或 WASD：两个棋子一起走
- Z / Backspace：撤销（不限次数）
- R：重来
- H：提示下一步（用了提示的这次通关不算最优）
- Esc：暂停
- 触摸屏：在任意位置滑动走一步；撤销、重来、提示、暂停在屏幕下方

界面支持中文和英文：默认跟随系统（或浏览器）语言，可在"设置 → 语言"里切换。中文字体是 Noto Sans SC 的子集，详见[决策 0007](docs/decisions/0007-bilingual-interface.md)。

每关显示 par（求解器算出的最少步数）。用 par 步过关，选关界面上会亮金点。卡住了可以跳过一关：通过第 n 关就同时解锁第 n+1 和 n+2 关。

## 运行

- **macOS**：`tools/export.sh` 生成 `build/macos/TandemSteps.zip`，解压后打开 `Tandem Steps.app`。本机构建的可以直接打开；包是临时签名（ad-hoc）、没有公证，从网上下载的副本会被 Gatekeeper 拦下，需要右键 → 打开。
- **Windows**：同一条命令生成 `build/windows/TandemSteps-windows.zip`，里面是一个单文件 `TandemSteps.exe`（64 位，游戏数据已内嵌）和字体许可证，解压后双击即可。没有代码签名，第一次运行 Windows SmartScreen 会提示"Windows 已保护你的电脑"，点"更多信息 → 仍要运行"。
- **Linux**：同一条命令生成 `build/linux/TandemSteps-linux.tar.gz`（x86_64，游戏数据已内嵌）。`tar -xzf TandemSteps-linux.tar.gz` 解压后运行 `TandemSteps/TandemSteps.x86_64`。需要较新的 64 位发行版和支持 OpenGL 3.3 的显卡驱动。
- **Android**：同一条命令生成 `build/android/TandemSteps.apk`（arm64，横屏，需要本机的签名密钥，见 [docs/release/android.md](docs/release/android.md)）。手机上滑动移动，下方有撤销、重来、提示、暂停按钮；返回键暂停，在标题界面按返回键退出。
- **iOS**：`tools/ios_sim.sh --install` 生成 Xcode 工程（`build/ios/`），编译模拟器版并装进已启动的 iOS 模拟器，自检第一世界。真机和 TestFlight 需要 Apple 开发者账号，步骤见 [docs/release/ios.md](docs/release/ios.md)。
- **网页**：`python3 -m http.server 8060 --directory build/web`，浏览器打开 http://localhost:8060 （单线程版本，不需要特殊的 HTTP 头）。
- **从源码**：安装 Godot 4.7，然后 `tools/run.sh`
- 构建自检：`tools/export.sh` 会让打好的 macOS 包无窗口跑一遍第一个世界；Windows 和 Linux 的程序在 Mac 上跑不了，改为把它们内嵌的数据包载入本机引擎，用同样的方式跑一遍第一个世界；网页版打开 `index.html?verify-world=1`，结果在浏览器控制台。

## 开发

| 命令 | 作用 |
|---|---|
| `tools/check.sh` | 全部检查：导入、冒烟、单元测试、40 关求解校验、40 关端到端回放、手感检查、菜单流程 |
| `tools/levels.sh` | 重算每关 par，生成[难度报告](docs/levels/difficulty-report.md) |
| `tools/shoot_levels.sh` | 逐关截图 |
| `tools/playlog.sh` | 把本地试玩记录汇总成 `tmp/playtest-report.md`，和难度分对比 |
| `python3 tools/gen/levelgen.py` | 关卡搜索器 |
| `python3 tools/gen/audio.py` | 重新生成音效和音乐 |

## 这些检查能证明什么，不能证明什么

能证明：每关都可解、par 是真正的最少步数、最优解在真实游戏场景里能通关、每种新机制是它第一关的必需条件、动画音效等反馈确实会触发、存档能读写。

不能证明：好不好玩。难度分是启发式公式，手感数值没经过真人验证。这要等人玩过才知道。

## 文档

- 给 Agent 的规则：[AGENTS.md](AGENTS.md)
- 游戏设计：[docs/design/GDD.md](docs/design/GDD.md)
- 决策记录：[docs/decisions/](docs/decisions/)
- 开发日志：[docs/devlog/](docs/devlog/)
- Agent 需要人或卡住的地方：[docs/process/autonomy-log.md](docs/process/autonomy-log.md)
- 素材来源：[assets/CREDITS.md](assets/CREDITS.md)
- 版本变更：[CHANGELOG.md](CHANGELOG.md)；GitHub 上的自动检查和发布：[docs/release/github.md](docs/release/github.md)

## 许可

代码和由代码生成的素材（画面、音效、音乐、关卡）以 [MIT 许可](LICENSE) 发布，与 Godot 引擎相同。

例外：中文字体子集 `assets/fonts/NotoSansSC-Medium-subset.otf` 是 Noto Sans SC 的子集，沿用 SIL Open Font License 1.1，全文见 [assets/fonts/OFL.txt](assets/fonts/OFL.txt)。打包出的游戏同时附带这份许可证。
