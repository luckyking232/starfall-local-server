# 星落单机主页运行层

原 `LoginScriptList` 在资源准备后加载 `persistentDataPath/o`。该文件读取 `StarfallStandalone/lua` 中的三个本地模块，关闭原更新和 SDK 登录入口。原登录窗的展示动画完成后，单机运行层读取本地档案，再通过原 `Net.OnConnected` 和 `LoginService.EnterGameReq` 启动登录。成功响应采用原 `Proto` 定义，经异步等待队列和 `Net.LuaMsgDispatcher` 交给原服务。`ActorMgr` 收齐必要响应后打开原 `HomeWindow`。

登录回包或必要数据初始化发生异常时，本次回包与尚未执行的过场回调作废，等待窗口和心跳关闭。游戏返回原登录界面并等待手动重试。原主页回调在最后一次初始化分发完整结束后才执行。

种子使用本地身份 `10001`、名称 `单机玩家`，初始成员为原配置 `BaseCard` 的 `10000101`。初始等级、品质、星阶、时装、技能、属性和战力均取自该成员的配置及原属性计算。原 `ActorService` 建立角色缓存，成员列表和详情沿用原缓存和 `CardMgr`。初始化活动、邮件和卡池读取返回本地状态，未实现的玩法写操作返回错误并释放等待。世界首领读接口只提供主页所需的无活动状态。

Android 宿主拥有持久档案。Lua 调用 `dev.fallstar.standalone.NativeBridge.dispatch(String)` 后，按请求标识读取 `StarfallStandalone/bridge-response.json`。初次成功启动用 CAS 写入档案创建时间，随后通过 `beginSession` 记录会话。Lua JSON 编解码保留有符号 64 位整数、稀疏数值键和空数组或对象的结构。

宿主复测命令为 `python -m pytest -q tests/test_runtime.py`。测试使用原 `Proto`、`Protoc`、`Net`、`MsgWaiter`、登录服务、原角色及成员数据模块和原配置。桌面测试用原 schema 驱动的宿主 protobuf 编解码器和文件桥接夹具替代 Unity 原生 `pb`、Java/SQLite 及窗口渲染。

设备验收可从应用持久目录的 `StarfallStandalone/diagnostics/lua.log` 查看 `entry`、`installed`、`local-session` 和 `home-initialized`。`home-initialized` 表示原 Lua 主页初始化等待已结束。Unity 画面可见、成员按钮和详情交互、native `pb` 与 Android Java 调用均以独立 APK 的设备验证为准。
