# 0010 开源到 GitHub，构建和发布交给 GitHub Actions

- 日期：2026-12-07
- 状态：已采纳

## 背景

用户把个人项目从公司 GitLab 搬到了个人 GitHub（`yangrui1930`），要求把本仓库公开，按开源项目管理，构建和发布由 GitHub 做。此前所有导出都在用户的 Mac 上跑 `tools/export.sh`，发布靠主站会话把包传到 xwting.cn。国内访问 GitHub Release 下载慢，xwting.cn 仍是国内玩家的主要下载地址。

## 决定

- **许可**：代码和代码生成的素材用 MIT（和 Godot 一致），版权人 yangrui。Noto Sans SC 子集仍是 OFL 1.1，许可证随包分发。
- **改写历史**：用 `git filter-repo --mailmap` 把提交里的公司邮箱换成 GitHub 的 noreply 地址，强推 `main`。所有提交号都变了，文档里引用的旧提交号已替换。旧 GitLab 远端停用，不再推送。新旧对照：

  | 旧 | 新 | 提交 |
  |---|---|---|
  | b398acf | 0ef54ef | M0 |
  | bc80abd | 4502d12 | 第一次网页发布的版本 |
  | 1fb1018 | 4d92e20 | Windows 包 |
  | 2cd1b1e | 5a62397 | Linux 包 |
  | caa913d | 60cc468 | 第二次发布（xwting.cn 线上版本） |
  | 9a6302a | 4c179cf | 第二次发布记录 |
  | 14c000f | 95499dd | iOS |

  完整对照在本机 `.git/filter-repo/commit-map`。
- **CI**（`.github/workflows/ci.yml`）：每次推送 `main` 和每个 PR，在 Ubuntu 上用无窗口的 Godot 4.7.2 跑 `tools/check.sh`。
- **发布**（`.github/workflows/release.yml`）：推 `v*` tag 时在 Ubuntu 上跑同一个 `tools/export.sh`，导出网页、Windows、macOS、Linux、Android；Linux 包直接运行自检，其余载入数据包自检；再用一台 macOS 机器真正运行 macOS 包（验证临时签名、通关第一世界）。全部通过后建 GitHub Release，附 SHA-256 和 CHANGELOG 里对应版本的说明。手动触发只构建不发布。
- **引擎来源**：Godot 编辑器和导出模板从 godotengine/godot 官方 GitHub Release 下载，SHA-512 写死在 `tools/ci/install_godot.sh` 里；只解压用到的 7 个模板文件，整体缓存。
- **Android 签名**：发布密钥和密码放在 Actions secrets（`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`），由用户自己设置，仓库里永远没有密钥。tag 构建缺密钥直接失败，不会发出没有 Android 包的版本。
- **v1.0.0**：tag 打在 `release/1.0` 分支上：它从 60cc468（线上版本）分出，只加了许可证、CHANGELOG 和构建脚本，游戏内容和线上版本完全相同。
- **部署网页版**（2026-12-07 补充，用户要求）：Release 发布后，`deploy-web.yml` 作为独立的任务把这个版本的 `TandemSteps-web.zip` 解压、预压缩（brotli + gzip，给 Caddy 的 `precompressed`），rsync 到 xwting.cn 的 `/tandem-steps/play/`，再在线上核对 index.wasm 返回 br 压缩、index.pck 和发布的一致。部署失败不影响 Release。也能手动运行，指定任意 tag。服务器那边由 WebStation 会话配置：部署密钥被强制成只能 rsync 进 play 目录。密钥在 secret `XWTING_DEPLOY_KEY`，主机指纹在变量 `XWTING_KNOWN_HOSTS`。
- **下载包名固定**：xwting.cn 不再托管下载包，改链接到 `https://github.com/yangrui1930/lockstep/releases/latest/download/<文件名>`，所以每次发布的文件名都不能改：`TandemSteps-windows.zip`、`TandemSteps-macos.zip`、`TandemSteps-linux.tar.gz`、`TandemSteps-android.apk`、`TandemSteps-web.zip`、`SHA256SUMS.txt`。
- **不做**：iOS 不进发布（等开发者账号，决策 0009）。

## 考虑过的方案

- 在 macOS 机器上导出全部平台：和本机流程一样，但 macOS 机器按 10 倍计费、更慢。Godot 能在 Linux 上导出并临时签名 macOS 包，所以只用 macOS 机器跑一次验证。
- 把 v1.0.0 打在当前 `main`：`main` 已经包含 iOS 那次提交对游戏代码的改动（安全区、启动画面），和线上版本不一样。
- 每次发布从 SHA512-SUMS.txt 在线取校验值：它和安装包来自同一处，防不了替换；写死更稳，升级引擎时一起改。

## 影响

- 任何人都能克隆、构建、提 issue 和 PR；每次推送都有自动检查。
- 发布不再依赖用户的 Mac，但 iOS 仍然只能在本机做。
- 改写历史后，旧的克隆要重新克隆（或 `git fetch && git reset --hard origin/main`）。
- 升级 Godot 时要同时改 `tools/ci/install_godot.sh` 的版本号和两个校验值。
