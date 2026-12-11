# Android 宿主

宿主使用官方包的 minSdk 22。使用现有 JDK 17 和 Android SDK 35 构建。SDK 默认取同级 `starfall-offline/tools/vendor/android-sdk`，也可用 `--sdk` 或 `STARFALL_ANDROID_SDK` 指定。

```powershell
python tools/build_host.py --output .local/host/classes.dex
python -m pytest -q tests/test_host.py
```

将输出加入候选 APK 的 `classes7.dex`，保留原有六个 DEX。`StandaloneApplication` 继承原 `com.ano.gshell.AnoApplication` 并调用原生命周期。编译桩仅用于 javac 和 D8 类路径。宿主初始化时只绑定应用 Context，第一次调用 `load` 时才读本机存档。

`BootActivity` 在后台准备资源。资源目录取 `Context.getExternalFilesDir(null)`，与原 Unity 的 `Application.persistentDataPath` 对应。每次尝试先移除上次发布的 `StarfallStandalone/preparation/ready.json`，再读取 APK 的 `assets/offline/manifest.json`。已安装的文件仍核验长度和 SHA-256。需要安装的文件经过同一文件系统上的 `StarfallStandalone/preparation/install.pending`，核验后原子替换目标。所有文件核验完毕才重新发布就绪标记，随后启动原 `com.unity3d.player.UnityPlayerActivity`。下次启动或点击重试时，已正确写入的文件直接通过校验，未登记的文件保持原样。启动、资源进度与失败原因写入 `StarfallHost` 日志。

Lua 同步调用 `NativeBridge.dispatch(String)`。私有 SQLite 数据库 `standalone-profile.sqlite3` 按 `config/runtime-contract.json` 维护版本、会话和本机档案。`load` 仅在存档行不存在时读取 APK 种子档。`beginSession` 同时增加会话和版本号。`save` 检查当前版本并在同一个事务中更新档案。宿主先准备并原子发布应答，再提交 SQLite 事务。应答发布失败会回滚，SQLite 报错会用错误应答覆盖成功应答。Lua 在同步调用返回后才读取应答，并校验请求 ID。应答位置完全不可写时抛出 `BRIDGE_RESPONSE_UNAVAILABLE`，避免沿用旧应答。

## 隔离的 Android 存档检查

```powershell
python tools/build_host.py --output .local/host/classes.dex --test-output .local/host/bridge-test.apk
adb install -r .local/host/bridge-test.apk
adb shell am start -n dev.fallstar.standalone.hosttest/dev.fallstar.standalone.BridgeTestActivity
adb logcat -d -s StarfallHostTest
adb shell am force-stop dev.fallstar.standalone.hosttest
adb shell am start -n dev.fallstar.standalone.hosttest/dev.fallstar.standalone.BridgeTestActivity --es phase reopen
adb logcat -d -s StarfallHostTest
```

首次运行需要空白的测试包数据。期望先见 `HOST_TEST_PASS initial`，再见 `HOST_TEST_PASS reopen`。测试 APK 使用专用包名、签名、自动打包的测试种子及真实 SQLite。它覆盖重复加载、期望版本冲突、回滚、重启后同一存档、64 位整数极值及超过 JavaScript 安全整数范围的 ID。
