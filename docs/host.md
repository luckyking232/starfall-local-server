# Android 宿主

宿主使用官方包的 minSdk 22。使用现有 JDK 17 和 Android SDK 35 构建。SDK 默认取同级 `starfall-offline/tools/vendor/android-sdk`，也可用 `--sdk` 或 `STARFALL_ANDROID_SDK` 指定。

```powershell
python tools/build_host.py --output .local/host/classes.dex
python -m pytest -q tests/test_host.py
```

将输出打包到候选 APK 的 `assets/offline/host.dex`。候选包保留原有六个根 DEX 与 `com.ano.gshell.AnoApplication`。Android 完成原应用初始化后启动 `android.app.NativeActivity`。原生入口加载宿主 DEX 并调用 `NativeBootstrap.start(Activity)`，宿主通过现有 Activity 显示准备进度、失败原因和重试操作。

后台准备使用 `Context.getExternalFilesDir(null)`，与原 Unity 的 `Application.persistentDataPath` 对应。每次尝试先移除上次发布的 `StarfallStandalone/preparation/ready.json`，再读取 APK 的 `assets/offline/manifest.json`。宿主逐个核验长度和 SHA-256，需安装的文件经过同一文件系统上的 `StarfallStandalone/preparation/install.pending`，核验后原子替换目标。所有文件通过校验后重新发布就绪标记。存档桥开启后，宿主显式启动原 `com.unity3d.player.UnityPlayerActivity`。下次启动或重试时，已正确写入的文件直接通过校验，未登记的文件保持原样。启动和资源准备进度写入 `StarfallHost`。

## 本机存档桥

Lua 每次发布一笔请求，将 `StarfallStandalone/bridge-request.pending` 原子重命名为 `bridge-request.json`。应用级 `FileObserver` 监听该重命名，由一个工作线程调用 `NativeBridge.dispatch(String)`。Bridge 通过应用 Context 绑定，保存到应用私有 SQLite 数据库 `standalone-profile.sqlite3`。

`load` 仅在存档行不存在时读取 APK 种子档。`beginSession` 同时增加会话和版本号。`save` 校验预期版本并更新存档。SQLite 提交前先写 `bridge-response.json`，文件发布失败会回滚。调用返回后，文件工作线程才原子发布 `bridge-ack.json`。Lua 等同一请求 ID 的成功 ACK，再读取对应应答。业务错误仍由应答文件返回。

每次进程首次启动存档桥时清理旧请求、应答、ACK 和临时文件。观察者由应用持有，启动页销毁后仍可接收请求。同一进程重复触发相同请求时复用完成状态，同 ID 不同内容返回 `BRIDGE_REQUEST_ID_CONFLICT`。单个应答槽已被后续请求使用时，旧 ID 重放返回 `BRIDGE_RESPONSE_EXPIRED`。派发抛出异常时 ACK 返回 `BRIDGE_DISPATCH_FAILED`。

进程内第一次准备前撤销旧的 `StarfallStandalone/bridge-ready.json`。资源通过校验且 FileObserver 确认收到同目录的原子重命名测试事件后，宿主才发布新的就绪文件。文件保存当前 PID 与 `/proc/self/stat` 字段 22 的原始十进制字符串。若 Android 从最近任务在新进程直接恢复 Unity，Lua 会通过 `dev.fallstar.standalone://bootstrap` 启动宿主并等待当前进程的就绪文件。宿主完成恢复后关闭准备页，回到既有 Unity 界面。进程内再次启动准备页会沿用正在监听的观察者。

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

首次运行需要空白的测试包数据。期望先见 `HOST_TEST_PASS initial`，再见 `HOST_TEST_PASS reopen`。测试 APK 使用专用包名、签名和测试种子。测试使用 Android FileObserver 和 SQLite，覆盖重复事件去重、期望版本冲突、应答发布失败回滚、强停重启后的存档与旧传输文件清理、进程就绪标记，以及 64 位整数保真。
