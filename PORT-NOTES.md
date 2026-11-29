# Android 移植与改动说明（CabinWorld 手机版）

这是 [Cabin World（小屋世界）](README.md) 的 **Android 移植分支**。

- 原作：**Cabin World by VADS**
- **安卓移植：嘿嘿嘿（[2858787648@qq.com](mailto:2858787648@qq.com)）** —— 安卓导出、触屏适配、打包与发布

包名 `com.vads.cabinworld`，当前版本见 `game/project.godot` 的 `config/version`。

上游工程与许可见 [LICENSE](LICENSE) 与 [LICENSE-NOTES.md](LICENSE-NOTES.md)：

- 代码 MIT，美术/数据/文档 CC BY 4.0，署名要求 **"Cabin World by VADS"**
- 例外：`game/assets/npcs/naiwa-*.png`、`shop-cashier-*.png` 是参考他人角色的同人图，**不可商用**，商用前请替换
- 本分支的修改以同样的许可发布；发布二进制或源码时请同时保留原作与本分支的署名

## 目录

```
game/           Godot 4 工程（脚本、场景、assets）
bridge/         宿主桥接示例（Node/Python 等）
data/           示例数据
docs/           文档与图片
examples/       各种宿主接入示例（astrbot / dsh / ...）
tools/          小工具
third-party/    引擎许可
```

## 跑起来（桌面）

1. 安装 **Godot 4.7.2 stable**
2. 打开 `game/project.godot`
3. F5 运行；`F6` 是家具布置编辑器

## 导出 Android APK

前置：

- **Android SDK**（build-tools 36 / platform 36）与 **JDK 17**
- Godot 的 **Android 导出模板**（与编辑器同版本）
- 一个 keystore（自测用 debug 的也行）

步骤：

```bash
export ANDROID_HOME=/path/to/android-sdk
export JAVA_HOME=/path/to/jdk17

godot --headless --path game --export-debug   "Android" out/CabinWorld.apk
godot --headless --path game --export-release "Android" out/CabinWorld-release.apk
```

`game/export_presets.cfg` 里的 `keystore/*` 已清空，请在你自己的机器上填：

```
keystore/debug="<你的 debug.keystore>"
keystore/debug_user="androiddebugkey"
keystore/debug_password="android"
keystore/release="<你的 release.keystore>"
keystore/release_user="<alias>"
keystore/release_password="<口令>"
```

> 注意：debug 签名的包装过之后不能再用 release 签名覆盖安装（`INSTALL_FAILED_UPDATE_INCOMPATIBLE`），
> 让测试者二选一，不要混着装。

需要的权限：`android.permission.INTERNET`（连本机宿主用），已写在导出预设里。
架构：`arm64-v8a` + `armeabi-v7a`，纹理压缩 ETC2/ASTC。

## 自测

内置一套回归自测（不依赖宿主）：

```bash
godot --path game --resolution 1280x800 res://tests/selftest.tscn
```

输出 `PASS` / `FAIL`，最后一行是汇总，退出码 0 表示全过。
`--headless` 会跳过"画面级"检查（需要真实渲染才有意义）。

## 手机适配要点

- 窗口高度 < 640 自动进紧凑模式：收起浮卡与右栏，房间独占，避免小窗/分屏互相压住
- 所有面板在独立 CanvasLayer 里，不被房间光照层染色
- 家具布置支持单指拖动、双指缩放/平移，触屏下提示文案不用键盘说法
- 相册支持客户端自己截房间图（`user://photos/`）
- 她闲下来会自己找事做、会自己出门、饿了先通知宿主（`need` 帧），睡着时任何走位都被挡下

## 与宿主的通信

游戏和"宿主程序"（跑她人格的那个进程）通过 **本机 TCP + 换行分隔 JSON** 通信：

- 默认 `127.0.0.1:18791`，口令 `dshcabin`
- 完整协议写在游戏内：**设置 → 教程 · 对接说明**（可一键复制全文）
- 代码入口：`game/core/vads_link.gd`

协议覆盖：握手、面板数据（usage/activity/world/album/memory）、聊天、走位（`walk.go` / `go`）、
身体动作（`body.do`）、经济、日记、`need`（她饿了会通知宿主）、`places`（能去哪）等。

## 已知限制

- 存档在 `user://`（Android 上是应用私有目录），卸载即丢；要保留请用同签名覆盖升级
- 相册的图必须由宿主以 base64 或 http 地址提供，或由客户端自己截图；游戏读不到宿主磁盘
- 宿主若回不合规字段，客户端会忽略该字段而不是崩溃（1.64 起）
