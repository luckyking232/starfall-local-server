# Android 宿主启动

包管理器照常启动原 `com.ano.gshell.AnoApplication`。桌面入口是 Manifest 声明的 `android.app.NativeActivity`，它加载对应 ABI 的 `libstarfall_bootstrap.so` 并调用 `ANativeActivity_onCreate`。原组件和应用工厂保留，宿主的 Java 类只放在 `assets/offline/host.dex`。原 Unity Activity 继续由 Android 正常启动。

原生入口在主线程打开本包的插件资产，把数据写进应用私有代码缓存。输出流打开后立即将临时文件设为只读，再写入、同步和原子发布。上次冷启遗留的临时文件会先清除。同进程内再次启动时直接调用缓存的 `NativeBootstrap.start(Activity)`。缓存持有 Java 类和方法 ID，当前 Activity 通过方法参数传入。链接器的 `NODELETE` 标志让缓存跨 NativeActivity 销毁保持到进程退出。 [Android NativeActivity 公开 ABI](https://android.googlesource.com/platform/frameworks/native/+/refs/heads/main/include/android/native_activity.h) · [Android 只读动态代码要求](https://developer.android.com/about/versions/14/behavior-changes-14#safer-dynamic-code-loading) · [Android 动态链接器](https://android.googlesource.com/platform/bionic/+/refs/heads/main/linker/linker_soinfo.cpp)

系统从最近任务直接重建原 Unity Activity 时，Unity 可以用 `Application.OpenURL("dev.fallstar.standalone://bootstrap")` 打开宿主。Manifest 为此添加独立的 `VIEW` 过滤器，带 `DEFAULT` 和 `BROWSABLE`，以实际包名作为 scheme，固定 host 为 `bootstrap`。桌面启动继续使用 `MAIN` 和 `LAUNCHER` 过滤器。

项目根目录可用现有 Clang、LLD 和 JDK 构建两种 ABI。构建沿用 JDK 的 JNI 函数表定义并使用 Android 目标类型，产物没有外部 ELF 动态依赖。

```powershell
python tools/build_native.py --abi arm64-v8a --output .local/native/arm64-v8a/libstarfall_bootstrap.so
python tools/build_native.py --abi armeabi-v7a --output .local/native/armeabi-v7a/libstarfall_bootstrap.so
python -m pytest -q tests/test_native_bootstrap.py
```

日志标签 `StarfallBootstrap` 记录 `native_onCreate`、`copy plugin complete` 和 `ClassLoader loaded NativeBootstrap`。同一进程再次打开宿主时应看到 `ClassLoader reused NativeBootstrap`。加载失败时同时记录失败阶段和 JNI 异常，并显示启动失败提示。原 Unity 与本地账号是否完成启动应按各自的运行日志及界面核验。
