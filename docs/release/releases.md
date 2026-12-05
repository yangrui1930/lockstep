# 发布记录

| 日期 | 版本（提交） | 平台 | 位置 | 说明 |
|---|---|---|---|---|
| 2026-12-05 | bc80abd | 网页 | https://xwting.cn/tandem-steps/play/ （介绍页 https://xwting.cn/tandem-steps/） | 第一次对外发布。中英双语，带 Noto Sans SC 子集。 |

## 网页版托管

- 放在用户的个人网站 xwting.cn（腾讯云轻量服务器 + Caddy）上，自己托管。由"主站页面和域名部署"会话（WebStation 仓库）负责部署，本仓库不放部署脚本。
- 文件预先压缩成 brotli/gzip，首次下载约 7 MB；服务器带宽约 3 Mbps，引擎文件 wasm 要下载 20 秒左右。再次访问时返回 304，不会重复下载。
- 风险：xwting.cn 用的是个人 ICP 备案，网络游戏属于需要前置审批的内容，也可能涉及版号。主站会话评估后推荐 itch.io，用户知情后仍选择放在自己的网站上，接受合规和带宽风险。

## 更新流程

1. 在本仓库改完后跑 `tools/check.sh`，再跑 `tools/export.sh`，重新生成 `build/web`。
2. 提交并推送，把新的提交号发给"主站页面和域名部署"会话。
3. 那边在 WebStation 里运行 `scripts/deploy-play.sh tandem-steps ../lockstep/build/web --apply`，只更新服务器上的 `/tandem-steps/play/`。
4. 在本表追加一行。
