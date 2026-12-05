# 素材来源

**除中文字体外，本项目的全部素材都由代码生成，没有下载、拷贝或购买任何外部素材。**

| 素材 | 生成方式 |
|---|---|
| 画面（棋盘、墙、棋子、门、压力板、坑、交换格、粒子、光晕） | 运行时用 Godot 的 `_draw()`、`GradientTexture2D`、`CPUParticles2D` 画出：`scenes/game/board_view.gd`、`scenes/game/piece_view.gd`、`scenes/game/game.gd`；配色 `scenes/game/palette.gd` |
| 背景（漂移网格、中心光、暗角） | 着色器 `scenes/shared/background.gdshader` |
| 菜单样式 | 代码里构建的 Theme：`scripts/ui/ui.gd` |
| 图标 | 手写 SVG：`icon.svg`；iOS 用的不透明 1024 版 `assets/icons/ios_1024.png` 由 `tools/gen/ios_icon.gd` 从它渲染 |
| 音效 `assets/audio/sfx/*.wav`（15 个） | `tools/gen/audio.py`：方波、三角波、噪声和包络，Python 标准库 `wave` 写出 |
| 音乐 `assets/audio/music/loop.wav` | 同一脚本：84 BPM、四和弦循环，低音 / 琶音 / 铺底 / 镲 / 主旋律，首尾无缝 |
| 字体（英文） | Godot 内置默认字体 |
| 字体（中文）`assets/fonts/NotoSansSC-Medium-subset.otf` | **唯一的外部素材**：Noto Sans SC Medium，来自 [notofonts/noto-cjk](https://github.com/notofonts/noto-cjk)（`Sans/SubsetOTF/SC/`），SIL Open Font License 1.1（全文 `assets/fonts/OFL.txt`）。用 `tools/gen/subset_font.py`（需要 fonttools）只保留 `data/i18n/zh.txt` 用到的字，8.3 MB → 62 KB。用户批准后下载（决策 0007） |
| 中文界面文字 | `data/i18n/zh.txt`，由 Agent 翻译 |
| 关卡 | `data/levels/*.txt`：每个世界第 1 关手搭，其余由 `tools/gen/levelgen.py` 搜索、人工挑选 |

重新生成音频：

```bash
python3 tools/gen/audio.py
python3 tools/gen/audio_report.py   # 数值检查和频谱图（Agent 听不到声音，用它代替）
```

引擎：Godot Engine（MIT 许可），许可全文见游戏内"制作名单"。
