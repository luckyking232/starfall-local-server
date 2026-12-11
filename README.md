# 星落单机版

当前范围：独立安装的原主页验证版。包名为 `dev.fallstar.standalone`，可与官方版并存；使用本地账号 UID 10001 / 单机玩家。跳过新手流程的本地起点采用原导航所需的账号 3 级，角色仍为 1 级。

原返回、主页和快捷跳转都按原版功能条件显示。早期 1 级本地档会通过原子存档接口补齐该导航门槛，保留其他已有数据。实际界面验收包含“主页→成员→角色详情→返回成员→返回主页”，以及快捷菜单和主页直达。

安装包内包含冻结资源，原 xasset 首启自动准备目录并直接读取包内资源卷。本地 Lua 初始化原主页、成员和初始角色详情，存档保存在本应用目录。APK 无网络和电话权限。首次保留原 SDK 条款与中文/日文配音选择。

战斗、抽卡、养成及其他完整玩法属于后续范围；当前未实现的请求会明确返回未实现。当前验收和证据见 [STATE.md](STATE.md)，生产接口见 [runtime-contract.json](config/runtime-contract.json)。

源码包含我们编写的运行层、构建工具、测试和研究记录。官方 APK、游戏素材、设备日志及签名私钥以本地输入保存。

构建使用现有 Python 3、UnityPy、lz4 和 Android build-tools 35.0；固定输入位置由工具校验。依次运行：

```powershell
python -X utf8 -B -m tools.compose_packed_runtime
python -X utf8 -B -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua
python -X utf8 -B -m pytest -q
```

输出 `.local/packed-build/starfall-packed-unsigned.apk`，随后用本地 Android 工具对齐和签名，并核实首条 Lua 资源仍在第 128 字节。正式交付只使用完成实机验收的签名 APK。早期 NativeActivity 宿主试验见 [历史合同](docs/research/native-host-contract-v1.json)，当前生产构建入口为 `tools/build_packed.py`。

