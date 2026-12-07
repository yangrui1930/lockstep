# Backlog

Agent 自己写卡、自己验收（见 AGENTS.md"工作方式"）。新卡加在"待办"末尾，ID 递增；开始做时移到"进行中"，完成后移到"已完成"，并写上验收结果。

模板：

```markdown
### T-000 标题
- 目标：一两句话
- 验收：可以检查的条目
- 不做：明确排除的东西
- 状态：todo / doing / done（日期）
```

## 进行中

（空）

## 待办

（空）

## 已完成

### T-016 开源到 GitHub，Actions 构建和发布
- 目标：仓库公开、加许可证；提交里不再出现公司邮箱；推送跑检查，打 tag 自动发布全部平台
- 验收：MIT 许可证 ✅；`git filter-repo` 改写后全部提交只用 noreply 邮箱，强推 ✅；全历史扫描没有密钥 ✅；CI 在 Ubuntu 上跑 `tools/check.sh` 通过 ✅；v1.0.0 Release 有五个包和 SHA256SUMS.txt，macOS 包在 macOS 机器上通关第一世界、临时签名，APK 证书和线上版本一致 ✅；仓库公开、开了 Issues、加了标签、CHANGELOG ✅
- 没验证：Windows、Linux 包在真机上启动（和以前一样）
- 不做：部署到 xwting.cn（WebStation 会话负责）；iOS 进发布
- 状态：done（2026-12-07；决策 0010）

### T-015 iOS 包（先在模拟器上验证）
- 目标：导出 iOS 的 Xcode 工程，在模拟器上装好、实际操作；为之后发 TestFlight 做好准备
- 验收：`tools/ios_sim.sh --install` 编译、安装，在模拟器里自检第一世界 8/8 ✅；iPhone 17 模拟器上滑动玩通 1-1（完美）、下一关、暂停、进度保存都正常，中文显示正常 ✅；图标 1024 不透明 ✅；按钮栏避开底部主屏幕指示条 ✅；`tools/check.sh` 全部通过 ✅
- 没验证：真机（要开发者账号）、真机帧率和手感、iPad
- 不做：签名、TestFlight 上传（等用户的 Apple 账号；步骤见 docs/release/ios.md）
- 状态：done（2026-12-05；决策 0009）

### T-014 触屏操作和 Android 包
- 目标：手机上能玩，并导出 Android 包
- 验收：滑动移动、按钮栏、过关按钮、返回键都有自动检查 ✅（feel_checks 新增 13 项）；`tools/export.sh` 导出签名的 APK，并校验签名和关键文件 ✅；模拟器上实际玩通 1-1（完美）并进入 1-2，返回键暂停，标题界面返回退出，中文正常，无脚本错误 ✅（`tools/android_check.sh`）
- 没验证：真机、滑动手感、刘海屏安全区
- 不做：竖屏布局，Google Play 上架（AAB、开发者账号）
- 状态：done（2026-12-05；决策 0008）

### T-013 Linux 包
- 目标：从这台 Mac 导出 Linux 包
- 验收：`tools/export.sh` 一并导出 `build/linux/TandemSteps-linux.tar.gz` ✅（28 MB，x86_64 ELF，内嵌数据包，tar 保留可执行权限，文件属主写成 root 而不是本机用户名）；内嵌数据包载入本机引擎能通关第一世界 8/8 ✅
- 没验证：没在真正的 Linux 上运行过（本机没有 Linux）
- 不做：ARM64、Flatpak/AppImage 打包
- 状态：done（2026-12-05）

### T-012 Windows 包
- 目标：从这台 Mac 导出能在 Windows 上运行的包
- 验收：`tools/export.sh` 一并导出 `build/windows/TandemSteps-windows.zip` ✅（单文件 exe，x86_64，内嵌数据包，37 MB）；exe 是有效的 PE32+ 64 位图形程序，版本信息为 Tandem Steps 1.0.0.0 ✅；内嵌数据包载入本机引擎能通关第一世界 8/8 ✅，换到别的目录运行也通过，给一个不存在的包则不会运行游戏 ✅
- 没验证：exe 本身没在 Windows 上运行过（本机没有 Windows，也没有 wine）。引擎部分是 Godot 官方模板，风险主要在显卡驱动：GL Compatibility 要求 OpenGL 3.3，不支持时 Godot 会自动改用 ANGLE（Direct3D 11）
- 不做：代码签名（要买证书）；32 位和 ARM64 版
- 状态：done（2026-12-05）

### T-011 中英双语界面
- 目标：所有界面文字有中文；设置里可以切换，默认跟随系统
- 验收：每条 `tr()` 文字、关卡名、世界名和制作人员名单都有中文，占位符一致，没有过期条目 ✅（`tests/unit/test_i18n.gd`）；切换语言会落盘、界面重建成中文 ✅（`tests/menu_flow.gd`）；标题、选关、设置、游戏、提示、过关、暂停、制作人员共 8 张中文截图逐张看过，没有截断或溢出 ✅；网页版固定英文（没有中文字体）✅
- 状态：done（2026-12-05；决策 0007）
- 追加：用户批准后附带 Noto Sans SC 子集（62 KB），网页版也能显示中文、可以切换语言；单元测试检查 zh.txt 里每个汉字都在字体里 ✅

### T-010 本地试玩记录与报告
- 目标：记录每次尝试的用时、撤销、重来、提示、死局，汇总成报告和难度分对比
- 验收：记录格式和汇总有单元测试 ✅（`tests/unit/test_play_log.gd`）；真实界面里通关一关写一行、没通关离开写一行"放弃" ✅（`tests/menu_flow.gd`）；设置里可以关掉并落盘 ✅；测试不写玩家的记录文件 ✅；报告用假数据跑通，能标出用时异常的关 ✅
- 状态：done（2026-12-05）

### T-009 提示
- 目标：H 键提示下一步；死局时提示撤销或重来；用了提示不算最优
- 验收：按提示走每关都恰好 par 步通关 ✅（40 关，`tests/unit/test_hint.gd`）；真实场景里按 H 出现两个箭头和按键名、下一步后消失、提示通关显示 SOLVED、死局时显示"No way to win" ✅（`tests/feel_checks.gd`，变异测试确认能失败）；截图看过 ✅
- 状态：done（2026-12-05）

### T-008 M5 发布候选
- 目标：macOS 和网页版安装包、README、商店文案
- 验收：安装包能启动 ✅（macOS 包开窗口截图看过；网页版在内置浏览器里打开）；能通关第一个世界 ✅（macOS 包 `--verify-world=1` 8/8；网页版 `?verify-world=1` 8/8；另在网页版用真实按键通关 1-1，PERFECT）
- 结果：发布名改为 Tandem Steps（决策 0005）。macOS 包 58 MB（universal，临时签名，未公证）；网页版约 39 MB（单线程）。导出模板经用户批准后下载（autonomy-log）。导出 universal 包要求打开 ETC2/ASTC 纹理导入，已在项目设置里打开。
- 状态：done（2026-12-05）

### T-007 M4 完整外壳
- 目标：标题、选关、设置（音量、全屏）、存档、制作名单、游戏内暂停
- 验收：冒烟测试 ✅（5 个场景）；存档读写测试 ✅（`tests/unit/test_save_data.gd` + `tests/menu_flow.gd` 走真实界面：选关→通关→磁盘上的存档有记录→解锁两关→设置改音量并落盘→重置进度只清记录）；所有界面截图看过 ✅
- 结果：菜单全部可用键盘操作；选关显示锁定 / 通过 / 最优步数通过；通关最后一关进制作名单（含 Godot MIT 许可全文）。`menu_flow` 抓到一个真 bug：过关后按 Enter，`reload_current_scene()` 立即移除场景，下一行访问视口为空 → 改成延后执行。
- 状态：done（2026-12-05）

### T-006 M3 表现
- 目标：霓虹几何画面、动画、粒子、音效、音乐
- 验收：逐张审截图 ✅（40 关，按世界拼图逐张看）；手感清单全部打勾 ✅（`docs/design/feel-checklist.md`，由 `tests/feel_checks.gd` 在真实场景里逐项证明，进 `check.sh`；变异测试确认检查有效）
- 结果：背景换成漂移网格着色器、墙不再填充；墙轮廓按整段合并，去掉了接缝处的亮点；`assets/CREDITS.md` 写明全部素材由代码生成。手感数值未经真人验证。
- 状态：done（2026-12-05）

### T-005 M2 40 关与难度曲线
- 目标：5 个世界 × 8 关，关卡文本格式保存
- 验收：每关可解 ✅（`tests/verify_levels.gd`，40/40）；每种机制的第一关通过必需性检查 ✅（去掉该机制后无解）；难度曲线报告 ✅（`docs/levels/difficulty-report.md`，每个世界内难度分单调不降）；40 关端到端回放 ✅；40 张截图逐张看过 ✅
- 结果：每个世界第 1 关手搭（演示关），其余从 `tools/gen/levelgen.py` 的候选里挑，世界最后一关混入前面世界的机制（决策 0004）。难度分只是启发式，不等于真人感受。
- 状态：done（2026-12-05）

### T-004 M2 四种新机制
- 目标：压力板和门、镜像、交换格、坑（规则见 GDD）
- 验收：每条规则有单元测试 ✅（`tests/unit/test_rules.gd`）；求解器和回放支持 ✅
- 状态：done（2026-12-05；规则在 M1 就一并实现了）

### T-003 M1 游戏场景、撤销、重来
- 目标：能玩的最小游戏场景
- 验收：5 个手搭关卡都可解；端到端回放（求解器的解当按键喂给真实场景）全部判定过关，并进入 `tools/check.sh`
- 结果：`scenes/game/`；5 个关卡（world1.txt）；`tests/verify_levels.gd` 和 `tests/replay_levels.gd` 进入 check.sh；故意把左右键映射弄反，回放 5 关全部报失败，证明回放真的会失败
- 状态：done（2026-12-05）


### T-002 M1 核心规则与求解器
- 目标：两个棋子、墙、终点的纯逻辑规则，关卡文本解析，BFS 求解器
- 验收：单元测试覆盖规则的每一条；求解器给出最优步数和解法
- 结果：`scripts/core/` 下 level / level_parser / rules / solver / puzzle_session；规则的每一条都有单元测试（test_rules.gd 21 个用例）
- 状态：done（2026-12-05）


### T-001 M0 骨架
- 目标：新项目能跑，复用 player-two 的工具链
- 验收：`tools/check.sh` 通过 ✅；推到 GitLab `yangrui/lockstep` ✅
- 结果：工具链、测试运行器、输入映射（方向键/WASD、撤销、重来、暂停）、文档骨架
- 状态：done（2026-12-05）
