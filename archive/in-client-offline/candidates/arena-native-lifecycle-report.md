# 原竞技窗口生命周期修复

施工基线 `6f9bb4d700343a020c208ca7493402beece48c61`。已验证的代码与测试提交 `c2a2f69332cfe7a61858f99181c413b7ff513c37`。本报告随后的提交仅记录证据。原设备失败记录保留在 [原 APK 调查](codex-arena-native-lifecycle-diagnosis.md)。

## 根因和行为

原 `FormationWindow` 按 `LuaWinRegister` 的 `close` 规则替换大厅。旧大厅 `OnClose` 原先无条件清空对练 scope，导致其后的 1414 被拒。资料窗的默认规则会隐藏布阵，隐藏的父窗仍有原 bridge。已关闭大厅也可留在原导航列表，但 `GetWindow` 无 bridge。原布阵返回时先初始化新大厅，随后才关闭旧布阵。

修复分别绑定流程所有者和实际开窗实例。原 1902、10117、10108、10103 的回包导航及原奖励按键转交流程。原敌卡和 NPC 头像导航按原参数打开子窗，父窗可按原规则隐藏。同名窗口需要实际原导航及匹配的打开参数才能接管流程。回调资格同时检查打开实例、原 bridge、开窗或隐藏状态和流程代际。隐藏时仍核对绑定子窗或原等待/确认层。真实 OnClose 调用原清理，以关闭实例本人识别退出，旧布阵的销毁不能清新大厅。

1414 绑定资料窗实参。错误回包释放其 Waiter，若同一个资料窗仍在则安全关闭空框。原 Waiter 条目固定首次请求的流程和窗代际，同序号重送不能继承新开窗。1113 绑定原榜单点击和 NPC UIN，人物资料窗仍用原只读分支。延迟回包再次检查当前会话。1503 维持原 1901 回包触发及下一更新开始求解，求解与最终派发检查同一个真实布阵实例。离开清理自己的等待和运行任务，终止未提交的首播；已提交战报可以继续由 1905 读取。

原 `SetViewAsync` 防护继续在写 UI 前检查代际，原布阵同步使用 `SetView`。最终 1503 派发与坏索引隔离保留，并有旧测试覆盖。在宿主中真实运行原 Lua 注册、UIHelper、窗口入口、服务、Waiter、Profile 和原求解器。C# 窗口管理、设备 codec、FairyGUI 渲染及触摸由宿主适配或留待实机。

## RED 和 GREEN

在隔离工作树设置 `$env:PYTEST_PLUGINS='build.arena_lifecycle_cached'` 后执行下列命令。普通沙箱启动 Lua 遇到 `WinError 623`，相同命令和工作目录受控重跑。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-native-lifecycle-red tests/test_offline_arena_lua.py -k native-lifecycle
```

基线输出 `1 failed, 23 deselected in 0.91s`。原 110101、110112 和 101902 真正派发，布阵开窗并关闭旧大厅，原 1414 在 `OfflineArenaTransport.lua:344` 因 scope 为空拒绝。断言为 `native 1414 did not render after original Hall close`。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-native-lifecycle-green tests/test_offline_arena_lua.py tests/test_offline_profile_json.py -k 'native-lifecycle or sparse_maps'
```

输出 `2 passed, 23 deselected in 1.50s`。扩展回放覆盖原攻防布阵、原卡详情、资料失败关闭和同 UID 重开、榜单 1113、只读奖励、战绩 1905、原等待下 1503 和真离开、同名普通 PVE 失去竞技资格。原首播只进一次；取消下一次待战保留之前的一份已提交战报。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-native-lifecycle-focused tests/test_offline_arena_lua.py tests/test_offline_arena_solver_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_loader_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_battle_lua.py tests/test_offline_expedition_lua.py tests/test_offline_music_preferences_lua.py
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-native-lifecycle-full
```

- 聚焦 `144 passed, 0 skipped in 52.14s`。首次聚焦跑到 `143 passed` 并报告缺少原 `build/profile.local-mail-window.json`。补齐逐字节校验的既有夹具后重跑。
- 标准 `429 passed, 0 skipped in 139.48s`。首跑 `2 failed, 427 passed, 0 skipped in 143.94s`。两个失败是隔离树缺用于邮件静态校验的 `profiles/local-mail.json`，以及 Git 中 LF 伴侣资产与原资源中 CRLF 的逐字节差异。在隔离树按 `tools/build-companion.sh` 现有的资产复制步骤物化资源字节并补齐固定邮件配置，两项专项 `2 passed in 0.11s`，再用相同标准命令重跑。临时输入不进入提交。
- 91 个竞技宿主回转件从既有标准产物复制到独立树 `build/original-bytecode/arena`，逐件比对既有聚焦产物和复制件的 SHA-256。历史 Mini1、Mini2、市集的回转件也逐件校验复制。原 IL2CPP 库及 JSON 测试夹具逐文件验证后复用。`resources`、`outputs/game-source-134405`、`outputs/game-code-134405` 和 `tools/vendor` 由链接只读复用。测试脚本和缓存留在独立树 `build`。

## 变更范围与实机待验

- `patches/lua/OfflineArenaUI.lua` 管理原流程转交、桥接身份、关闭与隐藏，以及原敌卡和榜单详情归属。
- `patches/lua/OfflineArenaTransport.lua` 固定原 Waiter 的首次请求所有者，检查延迟派发资格并收束已失效的资料窗。
- `patches/lua/OfflineArena.lua` 提供延迟派发前的现有会话复验。
- `tests/lua/offline_arena_test.lua`、`tests/test_offline_arena_lua.py` 增加原注册回放，现有回归使用打开 bridge。未更改原注册、原求解器、原战报格式、计次或排位。

原 APK 仍需固定包复审及真触摸复验。应核对 Android bridge 等值、所有旧 OnClose 实际顺序、native protobuf、实机首次播放和战报数据、时间轴及回放、冷启、多槽和性能。本修复未把未观察的同名关闭时序或宿主渲染算作设备通过。提交仅涵盖竞技修复和本报告。`luac54 -p` 及文件差异检查均通过。
