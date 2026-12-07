# GitHub 构建和发布

仓库：https://github.com/yangrui1930/lockstep 。设计取舍见[决策 0010](../decisions/0010-open-source-on-github.md)。

## 自动检查

每次推送 `main`、每个 PR：`.github/workflows/ci.yml` 在 Ubuntu 上用 Godot 4.7.2 跑 `tools/check.sh`。

## 发一个新版本

1. 在 `CHANGELOG.md` 把 `[Unreleased]` 里的条目移到新的 `## [x.y.z] - 日期` 下。
2. 提交、推送，等 CI 变绿。
3. `git tag -a vx.y.z -m "Tandem Steps x.y.z"`，`git push origin vx.y.z`。
4. Release 工作流：Ubuntu 上 `tools/export.sh` 导出全部平台并自检 → macOS 机器运行 macOS 包通关第一世界 → 建 GitHub Release，附五个包、`SHA256SUMS.txt` 和 CHANGELOG 里这一版的说明。
5. 需要更新 xwting.cn 时，把 tag、提交号和 `SHA256SUMS.txt` 交给 WebStation 会话（见 [releases.md](releases.md)），并在 releases.md 追加一行。

只想试构建、不发布：在 Actions 页面手动运行 Release 工作流（workflow_dispatch），包保存在这次运行的 artifact 里。

## Android 签名密钥（Actions secrets）

由仓库主人自己设置，Agent 不碰密钥。在本机运行：

```bash
base64 -i ~/.android/tandemsteps-release.jks | gh secret set ANDROID_KEYSTORE_BASE64 -R yangrui1930/lockstep
```

```bash
gh secret set ANDROID_KEYSTORE_PASSWORD -R yangrui1930/lockstep
```

第二条会提示输入密码，填 `~/.android/tandemsteps-release.env` 里 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 的值。密钥别名 `tandemsteps` 写在工作流里。必须用和 xwting.cn 上已发布 APK 相同的密钥，否则玩家无法覆盖安装。

## 升级 Godot

改 `tools/ci/install_godot.sh` 里的 `GODOT_VERSION` 和两个 SHA-512（取自官方 Release 的 `SHA512-SUMS.txt`），工作流的缓存会随之失效重建。
