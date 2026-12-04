# 0005 发布名改为 Tandem Steps

- 日期：2026-12-05
- 状态：已采纳

## 背景

"Lockstep" 是工作名，发布前要查重。网页搜索发现至少两款同名游戏，其中一款是 itch.io 上 GMTK Jam 的"同时控制两个角色"的解谜平台游戏（aioob.itch.io/lockstep），玩法相近，混淆风险高；另有一款 2022 年的同名手游。

## 决定

对玩家显示的名字改为 **Tandem Steps**：标题画面、制作名单、窗口标题（`application/config/name`）、商店文案。仓库名、目录名、文档里的工作名和第一个世界的名字仍叫 Lockstep，不改（改了只是噪音）。

## 考虑过的方案

- Paired Paths：itch.io 上已有同名的双角色解谜游戏。
- Step Together / Move Together / Link Twin：都已被同类游戏占用。
- Tandem Steps：搜索没有找到完全同名的游戏（"Tandem" 开头的有好几款，但名字不同）。

## 影响

- `config/name` 决定 `user://` 目录，存档位置从 `app_userdata/Lockstep` 变成 `app_userdata/Tandem Steps`。还没发布过，没有玩家存档需要迁移。
- 查重只做了网页搜索，没有查商标。真要上架商店前应再查一次。
