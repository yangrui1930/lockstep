# 0007 中英双语界面

- 日期：2026-12-05
- 状态：已采纳

## 背景

用户要求"做一版中文界面，双语可切换"。原有规则是只用 Godot 内置字体、不下载任何素材，而内置字体没有中文字形。

## 决定

- **英文原文就是键**：界面文字写成 `tr("Levels")`；中文放在 `data/i18n/zh.txt`，一行一对"英文<TAB>中文"，`\n` 表示换行。启动时由 `scripts/core/i18n.gd` 读进 `TranslationServer`。没用 Godot 的 CSV 导入：纯文本表不生成 `.translation` 导入文件，diff 一目了然，单元测试也能直接解析。
- **语言设置**：存档里的 `language` 取 `auto` / `en` / `zh`。`auto` 跟随系统语言，系统是中文就显示中文。设置界面里的"语言"按钮在两种语言之间切换，切换后重建当前界面。`--lang=en|zh` 只对本次运行生效，不写进存档（截图和调试用）。
- **字体**：最初只靠系统字体回退：桌面版能显示中文，网页版只能固定英文，因为浏览器里拿不到系统字体。用户决定附带中文字体，现在是：
  - Noto Sans SC Medium（[notofonts/noto-cjk](https://github.com/notofonts/noto-cjk)，SIL OFL 1.1）。Medium 和内置英文字体（Open Sans SemiBold）的粗细接近。
  - `tools/gen/subset_font.py` 只保留 `zh.txt` 用到的字（外加常用标点），8.3 MB 裁到 62 KB，不用 Git LFS。
  - 启动时挂到 `ThemeDB.fallback_font` 的 fallbacks 上：英文字形不变，缺的中文字形从 Noto 取，所有平台显示一致。不用另做 Theme，所有界面一起生效。
  - 网页版也能显示中文，有语言按钮，`auto` 跟随浏览器语言。
- **测试**：`tests/unit/test_i18n.gd` 检查 zh.txt 里每个汉字都在字体子集里；还会扫描所有 `tr("…")` 字面量，再加上关卡名、世界名、世界说明和制作人员名单，检查每一条都有中文、`%d`/`%s` 占位符一致、表里没有过期条目。`feel_checks` 和 `menu_flow` 固定用英文；`menu_flow` 另外验证切换语言会落盘、界面会变成中文。
- 中文名定为"齐步"（呼应工作名 Lockstep，也就是第一个世界的名字）。

## 代价和后续

- 字体是项目里唯一下载来的素材，是"素材全部由代码生成"的例外，经用户批准；许可证全文在 `assets/fonts/OFL.txt`。
- 新增界面文字时，必须同时在 zh.txt 里补上中文；用到新的汉字还要重跑 `subset_font.py`。两种遗漏都有单元测试兜底。
- 子集脚本需要 fonttools（不在标准库里）。只有改译文时才用得到，游戏和测试都不依赖它。
