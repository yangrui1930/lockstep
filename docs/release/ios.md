# iOS 构建

决策见 [0009](../decisions/0009-ios.md)。

## 现在能做的：模拟器

需要 Xcode 和 Godot 4.7.2 的 iOS 导出模板（已在导出模板里）。

```bash
xcrun simctl boot "iPhone 17"     # 或在 Simulator.app 里打开任意 iPhone
tools/ios_sim.sh --install
```

脚本会做这些事：

1. 用 "iOS" 导出配置生成 Xcode 工程到 `build/ios/`。
2. 合成 arm64 模拟器库，原因见决策 0009。
3. 用 `xcodebuild` 编译模拟器版 `TandemSteps.app`，不签名。
4. 装进已启动的模拟器，带 `--verify-world=1` 运行一次，从模拟器日志读结果。第一世界 8/8 通关才算通过。
5. 正常打开游戏。

不带 `--install` 时只编译，不安装。

2026-12-05 在 iPhone 17（iOS 27.2）模拟器上验证过以下几项：

- 系统语言是中文时界面显示中文；
- 滑动玩通 1-1，得到"完美"，"下一关"能进 1-2；
- 暂停按钮能用；
- 进度在重启后保留；
- 桌面图标正确；
- 第一世界自检 8/8。

## 等开发者账号下来：TestFlight

TestFlight 需要付费的 Apple Developer Program 账号。上传是对外操作，要用户登录并确认。

1. **团队 ID**：在 developer.apple.com → Membership 查到 10 位团队 ID，替换 `export_presets.cfg` 里 `application/app_store_team_id` 的 `0000000000`。
2. **App ID**：在 App Store Connect 新建 App，Bundle ID 用 `io.github.tandemsteps.game`。如果这个 ID 已被占用，就换一个，并同步改导出配置。
3. **导出**：`tools/ios_sim.sh` 的第一步就生成了 Xcode 工程。或者单独运行：

   ```bash
   godot --headless --path . --export-release "iOS" build/ios/TandemSteps.xcodeproj
   ```

   注意：如果之前运行过 `ios_sim.sh`，`build/ios/TandemSteps.xcframework` 里的模拟器库已被替换。真机归档不用这个库，但稳妥起见先重新导出一次。
4. **签名和归档**：用 Xcode 打开 `build/ios/TandemSteps.xcodeproj`，在 Signing & Capabilities 里选团队，勾选自动签名。然后选 Product → Archive。
5. **上传**：在 Organizer 里选 Distribute App → App Store Connect → Upload。
6. **出口合规**：游戏没有加密功能。在 App Store Connect 里回答"不使用加密"，或者在 Info.plist 里加上 `ITSAppUsesNonExemptEncryption = NO`。
7. **测试员**：在 TestFlight 页面加内部测试员（自己的 Apple ID），手机上装 TestFlight 应用后就能安装。外部测试员要先经过 Apple 的 Beta 审核。

账号下来后还要准备、目前没做的：

- App Store 截图；
- 隐私说明：游戏不收集数据，试玩记录只存在本机；
- 如果要支持 iPad，需要另做布局检查。
