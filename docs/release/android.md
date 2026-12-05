# Android 构建

## 需要的东西（本机已就绪）

- Godot 4.7.2 导出模板（含 `android_release.apk`）。
- OpenJDK 17：`brew install openjdk@17`（keg-only，路径 `/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`）。
- Android SDK：Homebrew 的 `android-commandlinetools`（`/opt/homebrew/share/android-commandlinetools`），里面要有 `platform-tools` 和 `build-tools`。
- Godot 编辑器设置（`~/Library/Application Support/Godot/editor_settings-4.7.tres`）里的 `export/android/java_sdk_path` 和 `export/android/android_sdk_path` 指向上面两处。

## 签名密钥（不进仓库）

- `~/.android/tandemsteps-release.jks`：发布密钥，别名 `tandemsteps`，有效期约 27 年。
- `~/.android/tandemsteps-release.env`：`GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD` 三个环境变量，`tools/export.sh` 会读它。两个文件权限都是 600。
- **要备份**：同一个应用的更新必须用同一把密钥签名。密钥丢了，已经安装的玩家只能卸载后重装。
- 没有这两个文件时，`tools/export.sh` 会跳过 Android，其他平台照常导出。

## 构建和检查

```bash
tools/export.sh          # 生成 build/android/TandemSteps.apk，并校验签名和关键文件
```

```bash
/opt/homebrew/share/android-commandlinetools/emulator/emulator -avd tandemsteps -no-window -no-audio &
tools/android_check.sh   # 安装、启动、截图到 tmp/android/title.png，检查 logcat 里没有脚本错误
```

模拟器 `tandemsteps` 是专为本项目建的（Pixel 7，API 35，arm64）。本机另一个 AVD `bountygo` 属于别的项目，不要用。

## 安装到手机

把 APK 传到手机上点开安装；系统会要求允许"安装未知来源的应用"。
