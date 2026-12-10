# Android 宿主

「星落本地服务端」的包名为 `dev.starfall.localserver`，支持 Android 7.0（API 24）及以上的 arm64-v8a 和 x86_64 设备。APK 使用 Chaquopy 直接打包仓库里的 `core/`，与 PC 端运行同一套 Python 核心。

## 安装与使用

1. 从[基础版本发布页](https://github.com/luckyking232/starfall-local-server/releases/tag/v0.1.0-foundation)下载 `starfall-local-server-dev.apk`，或在 [CI](https://github.com/luckyking232/starfall-local-server/actions/workflows/ci.yml) 选择成功运行的 `android-dev-<commit>` 产物。校验随包 `SHA256SUMS` 后安装，打开「星落本地服务端」。这是 debug 签名开发包；稳定发行签名与跨构建无损升级仍待独立建设。
2. 点「启动本地服务」。显示「正在本机监听」后，界面会列出本机地址、实际端口和开发档。Android 13 及以上可允许通知，从通知可以回到控制台或停止服务。
3. 点「运行同核自检」。自检通过本机 TCP 网关读取角色和背包、执行一次升级并重新读取。升级与材料消耗会写入本应用的私有 SQLite 数据库。停止后重新启动会继续使用该合成开发档。
4. 点「停止本地服务」关闭监听。App 检测到可启动的原游戏时，可点「打开原游戏」通过系统正常打开它。原客户端的更新、SDK、登录和网关接入属于待验证的 ACCESS-01。

## 构建

需要 JDK 17、构建机 Python 3.13、Android SDK Platform 35 和 Build-Tools 35.0.0。设置 `ANDROID_HOME` 后，从仓库的 `android/` 目录运行以下命令。

```sh
./gradlew --no-daemon :app:assembleDebug
```

在 Windows PowerShell 使用 `.\gradlew.bat --no-daemon :app:assembleDebug`。输出为 `android/app/build/outputs/apk/debug/app-debug.apk`。

版本组合为 Gradle 8.11.1、Android Gradle Plugin 8.9.2 和 Chaquopy 17.2.0。Gradle Wrapper JAR 来自官方 v8.11.1 标签，SHA-256 为 `2db75c40782f5e8ba1fc278a5574bab070adccb2d21ca5a6e5ed840888448046`。Gradle 分发包的 SHA-256 固定在 Wrapper 配置中。[Gradle 校验和](https://gradle.org/release-checksums/)、[AGP 8.9 兼容信息](https://developer.android.com/build/releases/agp-8-9-0-release-notes)、[Chaquopy 兼容表](https://chaquo.com/chaquopy/doc/current/versions.html)

## 模拟器验收

在干净的 API 35 x86_64 模拟器连接后，从 `android/` 运行以下命令。

```sh
./gradlew --no-daemon :app:connectedDebugAndroidTest
```

设备测试通过前台服务启动嵌入核心并检查实际 TCP 监听，运行升级自检、停止监听后重新启动，再逐项核对角色、背包和同步版本。它可在只有服务端 APK 的模拟器上运行。测试报告位于 `app/build/reports/androidTests/connected/debug/`。
