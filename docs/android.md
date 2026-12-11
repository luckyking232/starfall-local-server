# Android 宿主

「星落本地服务端」的包名为 `dev.starfall.localserver`，支持 Android 7.0（API 24）及以上的 arm64-v8a 和 x86_64 设备。APK 使用 Chaquopy 直接打包仓库里的 `core/`，与 PC 端运行同一套 Python 核心。

## 安装与使用

1. 从[基础版本发布页](https://github.com/luckyking232/starfall-local-server/releases/tag/v0.1.0-foundation)下载 `starfall-local-server-dev.apk`，或在 [CI](https://github.com/luckyking232/starfall-local-server/actions/workflows/ci.yml) 选择成功运行的 `android-dev-<commit>` 产物。校验随包 `SHA256SUMS` 后安装，打开「星落本地服务端」。这是 debug 签名开发包；稳定发行签名与跨构建无损升级仍待独立建设。
2. 点「启动本地服务」。显示「正在本机监听」后，界面会列出本机地址、实际端口和开发档。Android 13 及以上可允许通知，从通知可以回到控制台或停止服务。
3. 点「运行同核自检」。自检通过本机 TCP 网关读取角色和背包、执行一次升级并重新读取。升级与材料消耗会写入本应用的私有 SQLite 数据库。停止后重新启动会继续使用该合成开发档。
4. 点「停止本地服务」关闭监听。App 检测到可启动的原游戏时，可点「打开原游戏」通过系统正常打开它。原客户端的更新、SDK、登录和网关接入属于待验证的 ACCESS-01。

## 本地版本服务

本功能随包含该变更的CI开发包提供；固定的`v0.1.0-foundation`旧包只含原基础能力。选择开发包时核对具体commit和随包校验和。

启动时同一个Python核心另外监听回环HTTP。界面显示更新端口、资源就绪状态、TCP连接、HTTP请求和HTTPS CONNECT计数。停止按钮和通知动作同时关闭两种监听；同核自检仍只验证合成业务。

当前资源导入是开发者步骤：从用户自己已有的本地资源取得原始`versions.json`及它引用的四份目录文件，放到本应用私有`files/server/resources`，然后停止并重启服务。文件名前缀为小写arts/data/other/video，目录字节不解码或重写。没有完整快照时更新接口返回503，原有开发档仍可使用。图形化文件导入还需后续实现；不要清空或覆盖原游戏数据来准备快照。

本机查询路径为`/Android/UpdateInfo/updateinfo.json`，以界面中的HTTP端口为准。它返回本地生成的版本信息，清单及目录按原始字节提供。监听就绪或直接查询200都不证明原版采用了响应；原版固定HTTPS入口、网络路径和后续启动另按[接入验收](access.md)记录。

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

设备测试通过前台服务启动嵌入核心并检查实际TCP/HTTP监听。它覆盖缺资源503、合成快照200、int64时间戳、原样清单和二进制目录、通知停止及端口释放，同时运行升级自检并核对重启后的角色、背包和同步版本。它可在只有服务端APK的模拟器上运行，不接触官方服务。测试报告位于`app/build/reports/androidTests/connected/debug/`。
