# 原远征空白窗关闭续修复审

基线 `cce03e862450e1a5267eb1a49a83af591d819fc3`，候选 `3186bcde61e94534013e032e43b2369051564631`。复审针对固定的 17,918 字节差异包，独立执行 `git diff --check` 通过。

## 规格复审

**符合。** 原 APK 上已观察到 `6345078` 的远征 `-1000` 失败回包后空白窗仍在，手动走原 `CloseWindow` 会恢复 Home。候选在原 `MsgWaiter` 注册前捕获当时打开且前台的远征实例。原 `historyUI.current` 检查与 `historyUI.dispatch` 仍照常执行，普通响应沿原 `Net.LuaMsgDispatcher`。候选派发后重核实例及前台，再原生关闭并安排原因浮层。仍为 `-1000` 空正文，未调用成功初始化、主动打开 Home 或新增存档写入。 [原派发与关闭](../patches/lua/OfflineBootstrap.lua#L856) [原设备恢复记录](offline-card-collection-report.txt#L73)

- 原 `UIHelper` 将 `UIMgr` 绑定到 `CS.UIManager.Singleton`。原 `HomeWindow` 将 `GetTopWindow()` 返回值和 `WinResConfig.HomeWindow.name` 直接比较，原 APK 探针实测该方法返回 `HomeWindow`。`GetWindow` 也由原 Lua 用于取得 native bridge。随后在 `6345078` 的 `StoryWindow` 上用原 `MsgWaiter` 建立诊断等待项，`NetCheckWindow` 打开且待回包数为 1 时，`GetTopWindow()` 仍为 `StoryWindow`。移除等待项后窗口关闭，revision 原值保留。 [C# 绑定](game-source-134405/UIHelper.lua#L1) [原客户端名称比较](game-source-134405/HomeWindow.lua#L81) [原 APK 等待层观测](offline-card-collection-report.txt#L75) [原窗口实例读取](game-source-134405/AbyssExploreFramingOperation.lua#L223)
- 无窗、发起时后台、送达时遮盖、已关及同名替换不会通过两次身份判断。领奖沿通用缺证提示，跳过远征窗口关闭处理。独立探针从后台发起信息查询，远征转前台后触发原 `MsgWaiter.timeoutCallback` 使用原序号重送，测试替身此时直接报远征为顶窗。原消息派发识别重复回包，当前窗口保留，临时档检查通过。 [实例检查](../patches/lua/OfflineBootstrap.lua#L868) [重送保护](../patches/lua/OfflineBootstrap.lua#L940)

## 质量复审

**Approved。** Critical 0，Important 0，Minor 1。

- **Minor，宿主替身的顶窗口径与原 APK 观测有差异。** 现有替身在等待时返回 `NetCheck`，同一帧加入第二条信息查询会让全部拒绝送达以后关窗计数仍为 0。按原设备证据在内存中校准替身后，同一探针通过。第一条拒绝在原派发移除自己的等待项后关闭远征一次，另一等待项仍存。第二条回复正常清空等待层，关窗计数未再增加。现有单请求回归的关窗断言有效，后续可按已观测的等待层行为固定这条并发用例。 [原等待层关闭条件](game-source-134405/MsgWaiter.lua#L132) [宿主顶窗模型](../tests/lua/offline_expedition_test.lua#L54)

独立运行的原序号重送探针与校准后的双请求探针均通过。实施报告中的 115 项聚焦和 353 项完整测试由实施者执行，复审未重跑这些套件。候选的原生自动关闭、恢复上一层与浮层画面仍待设备验收。复审仅写入本报告。
