# 发布记录

2026-12-07 改写过一次历史（提交邮箱换成 GitHub 的 noreply 地址），所有提交号都变了。本页和开发日志里的提交号已换成新的：旧 caa913d = 新 60cc468（tag `v1.0.0`），旧 bc80abd = 新 4502d12。对照表见[决策 0010](../decisions/0010-open-source-on-github.md)。

| 日期 | 版本（提交） | 平台 | 位置 | 说明 |
|---|---|---|---|---|
| 2026-12-07 | v1.0.0 | 网页 | https://xwting.cn/tandem-steps/play/ | 第一次由 GitHub Actions 自动部署（`deploy-web.yml`，手动运行 https://github.com/yangrui1930/lockstep/actions/runs/47795970246）。线上 index.wasm 返回 br 压缩，index.pck sha256 b565cb58…485b 和部署的一致 |
| 2026-12-07 | v1.0.0（633df12，游戏内容 = 60cc468） | 下载 | https://github.com/yangrui1930/lockstep/releases/tag/v1.0.0 | 第一个 GitHub Release，由 Actions 构建：网页、Windows、macOS、Linux、Android 五个包 + SHA256SUMS.txt。和 xwting.cn 上的线上版本游戏内容相同，APK 用同一把发布密钥（证书 SHA-256 bdace83e…cb6a）。包是重新构建的，校验值和下表不同 |
| 2026-12-05 | 60cc468 | 网页 + 下载 | 网页 https://xwting.cn/tandem-steps/play/ ；下载 https://xwting.cn/tandem-steps/#download | 网页版加触屏操作；新增 Windows、macOS、Linux、Android 下载（校验值见下表）。手机浏览器和各平台真机都还没实测 |
| 2026-12-05 | 4502d12 | 网页 | https://xwting.cn/tandem-steps/play/ （介绍页 https://xwting.cn/tandem-steps/） | 第一次对外发布。中英双语，带 Noto Sans SC 子集。 |

## 60cc468 下载包

| 平台 | 地址 | 大小（字节） | sha256 |
|---|---|---|---|
| Windows | https://xwting.cn/tandem-steps/download/TandemSteps-windows.zip | 38,442,660 | ad4cdb94793d98bd41de49d1373fd0249743d149c024fbb78bfcafa4adbd64dc |
| macOS | https://xwting.cn/tandem-steps/download/TandemSteps-macos.zip | 61,337,636 | 261ce0fcd7a63cb8fd0f28dc86bf6d903d9f5223e13afeaeb7ad963c163549c2 |
| Linux | https://xwting.cn/tandem-steps/download/TandemSteps-linux.tar.gz | 28,992,964 | 724853dae90ffb3f35a33974b734ddf48f34f3a8dcfcfdacfe0b3a265b5e809a |
| Android | https://xwting.cn/tandem-steps/download/TandemSteps-android.apk | 27,153,244 | 4dcc232de51cc0e3def794de6ce73c3f0056ec3ff901e6f4c88c8f9c953daad3 |

上线后核对过：四个地址都返回 200，文件类型和大小都对；APK 整个下载下来，校验值一致；网页版的 index.pck 和本地构建逐字节相同。网站上的 macOS 和 Android 文件改了名（加了平台后缀）。

## 网页版托管

- 放在用户的个人网站 xwting.cn（腾讯云轻量服务器 + Caddy）上，自己托管。由"主站页面和域名部署"会话（WebStation 仓库）负责部署，本仓库不放部署脚本。
- 文件预先压缩成 brotli/gzip，首次下载约 7 MB；服务器带宽约 3 Mbps，引擎文件 wasm 要下载 20 秒左右。再次访问时返回 304，不会重复下载。
- 风险：xwting.cn 用的是个人 ICP 备案，网络游戏属于需要前置审批的内容，也可能涉及版号。主站会话评估后推荐 itch.io，用户知情后仍选择放在自己的网站上，接受合规和带宽风险。

## 更新流程

从 v1.0.0 起，下载包由 GitHub Actions 构建并发布到 GitHub Release，网页版随后由 `deploy-web.yml` 自动部署到 xwting.cn（见 [github.md](github.md)）；xwting.cn 的下载按钮直接链接 GitHub Release。下面是以前本机构建、手工部署的流程，留作备用。

1. 在本仓库改完后跑 `tools/check.sh`，再跑 `tools/export.sh`，重新生成 `build/web`。
2. 提交并推送，把新的提交号和各下载包的 sha256 发给"主站页面和域名部署"会话（它上传的是自己存的快照，之后再导出不会改动线上的文件）。
3. 那边在 WebStation 里运行 `scripts/deploy-play.sh tandem-steps ../lockstep/build/web --apply`，只更新服务器上的 `/tandem-steps/play/`。
4. 在本表追加一行。
