# 第 1 期花田采撷与共用历史桥独立评审

基线 9e200d75ac669bce219a5bad3ae0a9b1ba25a713，候选 e41ae00e81d93593a6206e7930a11baae6fefbea。

## 规格符合度

- ❌ 发现问题。第 1 期结果窗凭据依赖原窗口在同一调用栈内初始化。旧倒计时的资源回调还能接管新场。两个时序在原字节码宿主上分别复现，影响原 3·2·1 与自然首局提交。见下文 Important。
- ✅ 配置保留原分期、花种数量与计分。首局以真实采集的计数复核包内容，零分、提前退出和后续局不落盘。跨日继续和其他缺证规则明确暂挂。[OfflineHistoricalMini1.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1.lua:7) [OfflineHistoricalMini1UI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:148) [OfflineHistoricalMiniGame.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMiniGame.lua:177)
- ⚠️ 真机原窗口初始化时序、关闭时取消资源回调的行为、实际点花和音画、原奖励显示和冷启仍待设备验收。实现报告记录 111 项聚焦和 382 项全量通过，均无跳过。本次只运行两个具名时序的最小宿主复现。[实现报告](<WORKSPACE>/starfall-offline/outputs/codex-historical-mini1-report.md)

## 优点

- 原控制器仍负责时间、生成和删除。桥只统计原格子点击成功，过期和自然清场沿原删除路径。冻结字节码用例实证四次原采集音效、75 分及精确原协议字段。[OfflineHistoricalMini1UI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:41) [offline_historical_mini1_test.lua](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini1_test.lua:96)
- 共用事务保持原 Profile / Bag 原子提交、每槽的精确本地 UID、按局和序号的幂等。Bootstrap 按原发包表身份和入口作用域选实例，历史回应按原监听器交付，迟到回应释放等待项。第 2 期物理保护仍在原世界实例上安装。[OfflineHistoricalMiniGame.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMiniGame.lua:134) [OfflineHistoricalMiniGameUI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMiniGameUI.lua:420) [OfflineBootstrap.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineBootstrap.lua:879) [OfflineHistoricalMini2UI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini2UI.lua:16)

## 问题

### Critical（必须修复）

无。

### Important（应该修复）

1. **结算窗初始化晚于原打开回调时，原结算按钮无法绑定。** 桥在原结束提示完成后只暂存 openingSubmit，原回调一返回便清空。结算窗 OnInit 迟到时取到空凭据，ownedView 随即丢弃 SetViewAsync 的 ready，结算窗没有可用按钮。原 OpenWindow 经过 UIHelper 的普通 native OpenWindow，宿主 OpenWindow 替身默认同步调用 OnInit。最小复现复用冻结原字节码，只把结算窗 OnInit 推迟到原结束动画回调返回后，断言“deferred original result initialization did not wire its buttons”失败。建议在原提交窗打开时，把凭据绑定到原 argTable 调用携带的本次提交列表对象，在 OnInit 核对对象身份和当前轮次后消费。[OfflineHistoricalMini1UI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:103) [结算窗接线](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:141) [原 OpenWindow](<WORKSPACE>/starfall-offline/outputs/game-source-134405/UIHelper.lua:40) [原提交参数](<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityMiniGameWindow.lua:11) [同步宿主替身](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini2_test.lua:215)
2. **旧倒计时异步视图可关闭新倒计时并发出新局开始消息。** 原倒计时 OnInit 的 SetViewAsync 回调之后才调用 UpdateInfo。补丁到 UpdateInfo 播放动画时才读取当前 view，因而旧 ready 迟到时绑定到了新视图。最小复现复用冻结原字节码，仅延迟旧倒计时 ready，关闭旧场和主窗，重进并打开新倒计时，再执行旧 ready 和旧动画回调，断言“stale countdown ready callback closed the current countdown”失败。原 OnClose 随即发送 START_GAME。建议倒计时 OnInit、资源 ready、动画完成和实际关闭相互核对同一窗口与场次凭据，同时保留合法的延迟关闭。[OfflineHistoricalMini1UI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:68) [原异步加载](<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityMiniGameCountdownWindow.lua:8) [原关闭消息](<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityMiniGameCountdownWindow.lua:61) [已有延迟关闭用例](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini1_test.lua:337)

### Minor（锦上添花）

无。

## 评估

**任务质量：Needs fixes**

**理由：** 两个窗口异步复现均使用原宿主字节码，改动限于窗口就绪时序，Profile 使用内存 IO。可信局的绑定需要覆盖打开、初始化和关闭的同一窗口生命周期。


# 异步生命周期修复二审

增量基线 e41ae00e81d93593a6206e7930a11baae6fefbea，修复提交 65261470f812b1059aaa45438f1a4414be95e598，候选 e1830f6a07043987526aaad81bf09fff26cb93f9。

## 规格符合度

- ✅ 两项 Important 均闭合。原游戏窗在合法启动时获得本局独有的原提交列表。原结果窗在 OnInit 按列表对象身份取得一次授权，资源就绪时再核对所在局。回归覆盖两个同为 75 分的真实自然局、迟到 OnInit、同内容伪造参数、重复初始化和跨入口旧窗口。[原提交列表](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:144) [结果窗绑定](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:198) [结果窗回归](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini1_test.lua:361)
- ✅ 原倒计时使用在打开时绑定的窗口凭据，旧 OnInit 或旧资源就绪无法接管新窗。原倒计时完成与原对局资源就绪可按任一顺序交付。回归覆盖合法延迟关闭、旧回调跨局及穿过 Mini2 入口。[倒计时打开](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:58) [倒计时初始化与动画](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:102) [延迟关闭回归](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini1_test.lua:337) [旧倒计时回归](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini1_test.lua:401)
- ⚠️ 两个额外的宿主演示只在一个特定前提下触发。宿主先从名称表移除旧窗，把旧 Lua OnClose 留到同名新窗已经打开后执行。此时旧倒计时 OnClose 会清掉新倒计时凭据，旧结算窗 OnClose 会撤销新结果的授权。同版 FormationMgrWindow 的设备观察表明，原管理器在关闭期间拦住同名重开，Lua OnClose 运行后才允许重新打开。待设备按 Mini1 窗口确认相同的生命周期顺序。两项演示使用冻结原脚本和内存 Profile，仅调整关闭事件交付顺序。[倒计时 OnClose](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:125) [结算窗 OnClose](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini1UI.lua:209)

## 优点

- 新窗口参数保留在本地桥，原 Service 仍生成原请求。共用桥只在第 1 期提供倒计时及原提交窗所属局时使用新分支，第 2 期沿既有启动和结果路径。[OfflineHistoricalMiniGameUI.lua](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMiniGameUI.lua:319)
- 实现报告记录两项定向回归先 RED 后 GREEN，95 项聚焦与 384 项全量通过，均无跳过。二审仅运行上述两个具名的原生边界替身演示，设备候选仍待验。[实现报告](<WORKSPACE>/starfall-offline/outputs/codex-historical-mini1-report.md)

## 问题

Critical、Important 和 Minor 均无新增发现。

## 评估

**任务质量：Approved**

两项已证实的异步缺口具有针对性修复和原字节码回归。附带的 OnClose 行为取决于原生管理器的同名窗口互斥，按上文作为设备校准项。
