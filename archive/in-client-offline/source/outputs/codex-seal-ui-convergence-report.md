# 原印章长按显示收敛

## 实机证据与原因

- 基线 `6be876c890e416686bf5dc4ee67a1d4d730477b4`。主代理在实机先测得存档和缓存为 15、面板为 6，随后恢复裸生产 Net，测得存档和缓存为 26、面板为 15。独立冷启重放 32 条旧回执均通过。实机从 26 长按至 30 时，缓存和面板均到 30，仍读到 `luaHandle=true nativeProgress=false nativeAny=false transition=false wait=false`。原 APK 的 `up` transition 探针读数约为 0.3 秒。主机复现使用的 0.130 秒、3 毫秒帧偏移和 0.258 秒取消时点均是模拟时间。[时序诊断](codex-seal-ui-timing-analysis.md) · [原生只读探针](../build/codex-resume-20261208/seals-tween-state-probe.lua)
- 原等级请求成功时，`Net` 先分发监听器，`SealService` 将完整职业行写进 `SealData`，随后调用窗口成功闭包。原 tween 完成后清 Lua 句柄、写等级标签并播放 `up`。旧 `up` 完成时原主面板直接写进度值，可能取消正在运行的新进度 tween，取消后没有 OnComplete 去清 Lua 句柄。接续成功闭包遇到非空句柄跳过播放且缺少最终刷新，缓存和两侧属性/等级因此失步。[原 Net](game-source-134405/Net.lua#L72) · [原 SealService](game-source-134405/SealService.lua#L37) · [原 SealData](game-source-134405/SealData.lua#L2) · [原 tween](game-source-134405/SealWindow.lua#L402) · [原进度赋值](game-source-134405/SealWindow.lua#L678) · [原长按成功](game-source-134405/SealWindow.lua#L780)
- 原 Net 在失败时调用独立 errorCallback；原大印章三个 Service 发起方法只提供 successCallback。MsgWaiter 已按原 sequence 释放消息等待并分开返回两个闭包。原窗口自己设置的 `waitMsg` 因收不到失败闭包而留在 true。[原 Net 失败](game-source-134405/Net.lua#L76) · [原 MsgWaiter](game-source-134405/MsgWaiter.lua#L98) · [原 Service 发起](game-source-134405/SealService.lua#L37) · [原等待字段](game-source-134405/SealWindow.lua#L485)

## 实现与边界

- 外置 loader 只在加载原 `SealWindow` 时安装适配，Bootstrap 首次读取穿戴信息时也会补装已由原 require 装载的窗口。安装标记使同一窗口模块重复调用保持幂等。适配通过 Lua upvalue 接入原主面板渲染器，仅给该渲染器及其子闭包增加局部手势、独立错误回调和突破弹窗调度。请求字段和协议名称与原 Service 一致，成功和失败仍由原 Net/MsgWaiter 分发，原 Service 监听器负责缓存，OfflineSeals 事务负责库存与回执。[适配](../patches/lua/OfflineSealUI.lua#L21) · [外置加载](../patches/offline.lua#L35) · [Bootstrap 装载](../patches/lua/OfflineBootstrap.lua#L790)
- 同一个视图至多保留一个检查。成功响应与原动画完成都合并登记，检查位于原回调栈之外，原生进度 tween 和 `up` 都空闲后用原两个局部渲染器同时重读当前缓存。若原生 Progress tween 确认不存在，清除滞留的 Lua 句柄。职业、子页、主/小印章页及隐藏/关闭会使旧视图代次失效，清 Lua 引用后才取消旧原生 tween。迟到同职业成功仅登记当前视图读新缓存。原突破闭包及原效果保留，只有属于已失效代次的 0.2 秒弹窗会被取消并恢复触摸。[适配](../patches/lua/OfflineSealUI.lua#L42) · [原渲染器](game-source-134405/SealWindow.lua#L93) · [原突破](game-source-134405/SealWindow.lua#L715) · [原窗口生命周期](game-source-134405/SealWindow.lua#L1055)
- 真实错误只清该请求的窗口等待，登记预览收敛并终止该次手势的后续动作。新触摸以当前缓存建立目标，原手势触发 0.5 秒和重复 0.125 秒、单击 tween 0.1 秒、长按 tween 0.125 秒、原音效/特效/transition、原一个大印章子页均继续沿用。首次 0 成长维持既有暂挂和原警告，未修改成本、概率或经济初值。[适配](../patches/lua/OfflineSealUI.lua#L148) · [原动画参数](game-source-134405/SealWindow.lua#L441) · [原长按](game-source-134405/SealWindow.lua#L750) · [原子页数量](game-source-134405/SealWindow.lua#L965)

## RED 和 GREEN

主机使用实际提取的 SealWindow、SealService、SealData、Net、MsgWaiter、原印章表以及生产 OfflineSeals/OfflineProfile。替身位于 C# 原生 UI/动画、Socket/二进制 protobuf 转换和持久文件 IO 边界。进度条替身在非同值 setter 时取消原生 tween 且不调用完成回调，transition 重复 Play 同步完成旧回调。测试计入保持原行为的控制组。

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence tests/test_offline_seal_ui_lua.py -k 'single or race or breakthrough'
```

- RED 在适配前得到 `2 failed, 1 passed, 10 deselected in 0.46s`。原单点通过。原连续长按得到 `RACE cache=15 level=6 left=16 handle=true native=false setterCancellation=0.258`，断言 `final visible level: expected 15, got 6`。原突破延迟期间切换职业后，旧弹窗仍出现，断言 `old breakthrough popup cancelled on selection: expected 1, got 2`。
- 外置加载器补接前，`tests/test_offline_loader_lua.py` 得 `1 failed, 1 passed in 0.41s`，原窗口还没有装载适配。新增小印章往返用例在补齐当前视图的左右共同刷新前得 `final left attribute: expected 16, got 12`。
- GREEN 的实测事件线得到 `RACE cache=15 level=15 left=28 handle=false native=false setterCancellation=nil` 和 `OFFLINE_SEAL_UI_OK race`。断言同时核对旧 `up` 无覆盖、进度和值/上限、左右属性、成本、真实事务累计消费、无等待和定时残留。
- 聚焦用例覆盖晚到成功回包、松手后无额外请求、长按多级合并、职业、内部分页、原小印章往返、隐藏/关闭再打开、原突破提示/收尾特效、材料不足、0 成长暂挂、旧错误后当前请求等待、主动取消后悬空清理和幂等装载。内部分页用例调用原渲染器的原内部入口，原窗口仍只显示一个主印章子页。

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence tests/test_offline_seal_ui_lua.py tests/test_offline_seals_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py
```

`40 passed in 3.34s`，其中 14 个真实原 Lua 界面用例。普通沙箱启动 Lua 得 WinError 623，测试用同一命令在受控权限运行。

## 完整标准测试

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence
```

`261 passed in 69.92s (0:01:09)`，退出码 0。与基线的提交差异通过 `git diff --check`。源码和测试路径的工作区状态为空。

## 自审与提交

- 自审时补测原小印章穿戴页往返，发现回到主印章面板时原左侧属性可能保留旧值。新视图代次现同时读取左右渲染器。验证了原成功仍先走 Service、错误从 Net 单独出栈、旧请求不释放新请求等待、旧动画在主动取消前先失效、定时收敛绘制前进度 tween 和等级 transition 均已空闲。
- 提交 `07c60dac1fb7ced08b0bd4cc5a22ba7429eafb7b`，`Converge original seal UI after offline growth`。六个文件为 [兼容模块](../patches/lua/OfflineSealUI.lua)、[Bootstrap](../patches/lua/OfflineBootstrap.lua)、[外置加载器](../patches/offline.lua)、[原窗口测试](../tests/lua/offline_seal_ui_test.lua)、[测试入口](../tests/test_offline_seal_ui_lua.py)、[加载器测试](../tests/lua/offline_loader_test.lua)。继续使用分支现有 Codex 提交身份，本机全局 Git 设置未改动。报告保留于被忽略的输出目录。
- 原生 protobuf、修复后的实际 APK 回调与动画、XLua 的 `debug.upvaluejoin` 和主动取消方法的实际调用仍待主代理复审及实机核验。主机已测试冻结原 Lua 及原配置，原始 APK、资源、TextAsset、STATE 和设备存档均未修改。

## 复审发现的回包乱序

原 Net/MsgWaiter 同时有两条不同且未消费的成长回包。旧窗口提交 3→4，回包延后 0.450 秒。重开读取已提交的 4，新窗口提交 4→5 并先收包，显示到 5。旧 sequence 2 后于新 sequence 4 交付时，原 Service 使用旧的完整职业行覆盖缓存，原窗口收敛后也显示回 4。原回包和两个等待器都经真实 Lua 分发；时间交错由测试调度构造。[原 Net 分发顺序](game-source-134405/Net.lua#L72) · [原 Service 替换完整职业行](game-source-134405/SealService.lua#L40)

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence tests/test_offline_seal_ui_lua.py -k old-success-reordered
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' 'tests/lua/offline_bootstrap_test.lua' '<WORKSPACE>/starfall-offline'
```

- RED 的原窗口用例输出 `REORDER stored=5 cache=4 before=5 after=4 oldSequence=2 newSequence=4 remaining=0`，断言 `original SealData level: expected 5, got 4`。同一过程在实际 Bootstrap 路由的倒序测试触发 `reordered seal reply retains the current wear state: expected 0, got 1`。
- 成功交付的穿戴全列表、穿/卸、升级、品质和增幅都可能覆盖完整数据。Bootstrap 在正常结算后依旧保留该请求的真实状态码与 sequence，投递前用 OfflineSeals 的唯读投影编码该职业的已提交最新行。全列表投影使用原离线读取器更新全部职业行。投递仍使用原 Net 与 Service，失败和暂挂入口沿用原路径。[离线投递](../patches/lua/OfflineBootstrap.lua#L732) · [印章投影](../patches/lua/OfflineSeals.lua#L372)
- GREEN 输出 `REORDER stored=5 cache=5 before=5 after=5 oldSequence=2 newSequence=4 remaining=0`。倒序测试按同一已提交快照核对 6 类原回包和原 Service 数据，检查原完整职业行不会回退已卸印章、等级、品质或增幅。两个测试都核对投递阶段没有改存档版本和历史回执，原窗口还核对旧回复没有触发新窗口音效。[原窗口乱序用例](../tests/lua/offline_seal_ui_test.lua#L515) · [Bootstrap 倒序用例](../tests/lua/offline_bootstrap_test.lua#L1496)

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence tests/test_offline_seal_ui_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_seals_lua.py tests/test_offline_loader_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py
```

`41 passed in 3.31s`，其中 15 个原 Lua 界面场景。

### 完整复测与复审提交

```powershell
python -B -m pytest -q --tb=short --basetemp build/pytest-seal-ui-convergence
```

完整标准测试 `262 passed in 73.17s (0:01:13)`，退出码 0。提交 `474177cbbedf8fc9702052098e3743a6f060eecb`，`Deliver current seal rows for reordered responses`。相对原任务基线的 `git diff --check` 通过，源码和测试路径的工作区状态为空。五个提交文件为 [Bootstrap](../patches/lua/OfflineBootstrap.lua)、[OfflineSeals](../patches/lua/OfflineSeals.lua)、[Bootstrap 测试](../tests/lua/offline_bootstrap_test.lua)、[原窗口测试](../tests/lua/offline_seal_ui_test.lua) 和 [测试入口](../tests/test_offline_seal_ui_lua.py)。原生 protobuf 和 APK 实机验证仍由主代理接续。
