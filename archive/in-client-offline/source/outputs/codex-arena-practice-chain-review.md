### 规格符合度

- ❌ **发现问题。** 原窗口异步初始化未绑定打开代际，已提交战果的重试绕过布阵离窗门，单条坏索引会阻止 10103 列出其余有效战绩。三个聚焦反例见下。 [窗口初始化](../patches/lua/OfflineArenaUI.lua#L147) [重试派发](../patches/lua/OfflineArenaTransport.lua#L210) [战绩列表](../patches/lua/OfflineArena.lua#L510)
- ✅ 1901 先验证对练意图和双方快照，原 BattleService 收包自动发 1503。Bootstrap 已登记原 MsgWaiter 后才转入竞技队列，原更新回调才加载私域求解器和分批推进。同一预约并发重送合用任务和提交，其他序号逐项释放。 [原自动 1503](game-source-134405/BattleService.lua#L54) [注册顺序](../patches/lua/OfflineBootstrap.lua#L1071) [原更新求解](../patches/lua/OfflineArenaTransport.lua#L233) [任务及订阅](../patches/lua/OfflineArenaTransport.lua#L305)
- ✅ 三个 NPC 共享原 50300101 模板和稳定 int64 身份，1414 和 1113 从同一组卡投影，错配卡拒绝。场景 5 攻防分开，防守保存 wire 坐标，校验时镜像，建筑验证真实库存、格位、授权及原费用上限。原计次与排位保持暂挂，单次提交仅更新本地对练索引及回执，购买、清 CD 和领奖均走明确拒绝。 [NPC 和阵容](../patches/lua/OfflineArena.lua#L117) [格位及库存](../patches/lua/OfflineArena.lua#L176) [攻防读取与保存](../patches/lua/OfflineArena.lua#L314) [资料来源](../patches/lua/OfflineArena.lua#L362) [事务](../patches/lua/OfflineArena.lua#L484) [暂挂路由](../patches/lua/OfflineArenaTransport.lua#L15)
- ⚠️ **留给 Task 3 实验。** 本轮可核资产读取路径和原物理资产提取命令。341 个原模块和 native codec 的既有实机证据属于 Task 1。当前固定 HEAD 的原触摸、窗口布局与离窗时序、真胜负首播和结果、NPC 资料、合法攻防、冷启数据页、时间轴、回放及真实 protobuf 缺省仍需根在原 APK 核实。11 秒保护值、主线程加载及编码和存档耗时需在原机校准。实现者报告的 125 聚焦、421 标准及 0 跳过均为宿主口径。 [生产物理读取路径](../patches/lua/OfflineBootstrap.lua#L734) [本次宿主结果及资产命令](codex-arena-practice-chain-report.md#L30) [Task 1 实机](codex-arena-solver-native-acceptance.md#L3) [Task 3](../docs/superpowers/plans/2026-12-08-arena-practice-chain-task.md#L92)

### 优点

- 领域、原窗口适配和原网络调度分层。共享原 PVE 卡单位构建和种子入口，冻结玩家的真实印章与图鉴、藏品增益。原求解器继续由外置物理模块提供。 [共有入口](../patches/lua/OfflineBattle.lua#L205) [原养成注入](../patches/lua/OfflineBootstrap.lua#L714) [原物理读取](../patches/lua/OfflineBootstrap.lua#L734)
- 战果提交前检查原 `BattleCompleteData`、1503/1905 回包及信封往返。JSON 只留一份带长度及校验值的 ASCII 正文和元数据，回执仅留引用。读取工作流核对槽、玩家、对手和原战斗序号，原数据、时间轴和回放测试共用 1905 的正文。 [回包预检与提交](../patches/lua/OfflineArenaTransport.lua#L255) [单份正文](../patches/lua/OfflineArena.lua#L494) [读取绑定](../patches/lua/OfflineArena.lua#L431) [三个原战报按钮](../tests/lua/offline_arena_test.lua#L174)
- 宿主用例实际接通原 BattleService、原 MsgWaiter 和原更新管理器，检查原 1503 的注册顺序、两种网络序号重送、写入前后故障、消息丢失与新进程恢复。旧对手的原 `ld` 回调也有逆序实测，能保护 `FormationMgr.cachedLastFormationParams`。 [原请求测试](../tests/lua/offline_arena_test.lua#L329) [逆序测试](../tests/lua/offline_arena_test.lua#L248) [新进程](../tests/test_offline_arena_lua.py#L28)

### 问题

#### Critical（必须修复）

- 无。

#### Important（应该修复）

1. **原窗口异步初始化可能越过关闭或重开的代际。** ArenaWindow 的包装在调用原 `OnInit` 前设置上下文，却把 `SetViewAsync` 的回调原样交给原桥。原回调先写模块级 `uis`，再发 10101。关闭后重开，宿主手动投递旧回调，可见第一代组件被渲染，旧回调发出 10101 并继承第二代上下文。RPC 的延迟回复校验过晚，因为它捕获的是已经换代的上下文。`trackPanel` 同样只在 `OnInit` 调用点登记代际。应按打开实例给原异步视图回调加代际判断，关闭时失效，在回调改动组件或发请求前核验。继续保留原延迟资源加载。此反例验证 Lua 处理迟到回调的行为，原 native 桥是否在外层取消旧回调仍待原机核实。 [本地入口](../patches/lua/OfflineArenaUI.lua#L147) [子面板登记](../patches/lua/OfflineArenaUI.lua#L339) [原 OnInit](game-source-134405/ArenaWindow.lua#L8) [反例](../build/codex-arena-practice-review/boundaries.lua#L8)
2. **已提交回包的重试有独立的离窗缺口。** 普通 update 调用 `formation_open()`。历史回执恢复经 `defer` 直接进入 `publish`，只比较上下文身份和 waiter。复现中重试排队后 `formation_open()` 变为 false，竞技上下文仍有效，派发一次成功 101503。原监听随后会调用 `BattleMgr.InitBattle`。应在所有首播派发路径共享同一最终窗口资格检查，并逐项释放失效 waiter，战报仍可经 1905 读取。 [派发门](../patches/lua/OfflineArenaTransport.lua#L210) [普通 update](../patches/lua/OfflineArenaTransport.lua#L233) [历史回执重试](../patches/lua/OfflineArenaTransport.lua#L298) [原播放调用](game-source-134405/BattleService.lua#L107) [反例](../build/codex-arena-practice-review/boundaries.lua#L83)
3. **一条损坏的索引会遮蔽其它有效战报。** 10103 逆序遍历 `recordOrder` 时对每项直接调用会抛错的 `recordFor`。先读到已有有效记录，随后只增加一个指向缺失记录的索引，10103 整体失败并结束等待，原列表无法访问该有效记录。应逐项验证并保留其余有效条目。坏数据仍在 1905 明确拒绝，读取不写档。现有宿主用例只损坏 1905 的正文，未覆盖混合有效、无效索引的列表。 [索引断言](../patches/lua/OfflineArena.lua#L431) [批量列表读取](../patches/lua/OfflineArena.lua#L510) [现有损坏用例](../tests/lua/offline_arena_test.lua#L491) [反例](../build/codex-arena-practice-review/boundaries.lua#L51)

#### Minor（锦上添花）

- 防守保存和读取都没有传递 `ArenaDefenseFormation.level`。冻结协议将该字段用于防守匹配，原本地编辑器复制编队且没有设置它的操作。本地模式可沿原缺省处理，并明确将该字段留给正式匹配，避免将缺省 0 用作有证的匹配等级。 [防守处理](../patches/lua/OfflineArena.lua#L335) [原复制](game-source-134405/FormationWindow.lua#L198) [字段合同](../build/protocol-current.proto#L4160)
- 静态覆盖表只要发现 Bootstrap 的入口标记，就从固定常量下发整组 `implemented_partial`。缺失某个域 handler 或 transport 分支也能保留这个状态。覆盖登记可从实际定义提取，异步专用路由和明确禁用项可从 transport 的注册点识别。 [路由判据](../tools/rpc_coverage.py#L169) [登记逻辑](../tools/rpc_coverage.py#L214) [现有覆盖测试](../tests/test_rpc_coverage.py#L65)

### 评估

**任务质量** `Needs fixes`

**理由** 真实计算、单次事务及原回放数据通路已接通。旧回调仍可污染新的窗口代际，已提交回包仍可在原布阵不可见时请求首播，一条索引损坏会挡住其他有效战报。修复这些本地边界后再进入 Task 3。

### 核查记录

- 固定 `b34ef5fb8d21b495cafb453566ba3bfb605a675d..8bb64559894ae61a04318438359d7dc9f78c135c`。顺读 214,014 B 审阅包，按连续偏移补齐被截断的输出。为核验 hunk 中断处的重发序号与注册顺序，仅通过固定 HEAD 读取 `OfflineBootstrap.lua:1000–1079`。同期 DNS 计划及世界 BOSS 研究属于根工作。 [审阅包](codex-arena-practice-chain-review-package.diff) [任务简报](../docs/superpowers/plans/2026-12-08-arena-practice-chain-task.md)
- 原源码定向核查包括 `SetViewAsync` 和关闭时序，原竞技布阵与回复链，MsgWaiter 的逐项释放和 Net 的成功监听，原详情与奖励的消费者。宿主聚焦反例使用原 ArenaWindow 与两个实际变更模块，对原 Unity 异步投递、codec、档案和 waiter 只做对应边界所需替身。普通沙箱报 WinError 623 后用 Python 子进程执行相同 Lua 命令受控复跑。最后一次输出为 `inherited new owner=true`、`10103 ok=false` 和 `formation visible=false committed reply dispatches=1 releases=0`。退出码 1 来自三个断言。 [原窗口关闭](game-source-134405/ArenaWindow.lua#L444) [原等待项清理](game-source-134405/MsgWaiter.lua#L97) [聚焦反例](../build/codex-arena-practice-review/boundaries.lua)

## 2026-12-08 修复复审

### 规格符合度

- ✅ **三项 Important 均关闭。** 固定修复范围 `25da5a6124b81ff4d968909697428a8e30ed69af..4e611ebddf7afec41758fb40b4c01f7be93718d1`，代码提交 `4eb7230c78ab2db98b919fcd807215dc3b2c187c`。本节对应两提交、六文件、53,547 B 的窄包。 [修复简报](../docs/superpowers/plans/2026-12-08-arena-practice-chain-fixes.md) [固定修复审阅包](codex-arena-practice-chain-fix-review-package.diff)
- ✅ **原窗口异步回调归属。** 打开大厅及三个追踪子窗时，`initView` 绑定上下文和窗名代际。原 `SetViewAsync` 交回组件时先检查归属，再调用原回调。关子窗清该窗代际，离大厅清当前上下文及所有子窗代际。代理保持原桥接收者和 1414 卡详情读取的 `argTable`。永久用例以原大厅回调验证关闭后、重开前后和反序就绪，随后混投原排行、战绩和卡详情回调，并验证有效大厅实际交付 10101。 [公共回调守卫](../patches/lua/OfflineArenaUI.lua#L143) [大厅挂载](../patches/lua/OfflineArenaUI.lua#L164) [子窗挂载](../patches/lua/OfflineArenaUI.lua#L363) [永久用例](../tests/lua/offline_arena_test.lua#L201) [原卡详情桥参数](game-source-134405/FormationCardTipsWindow.lua#L10)
- ✅ **1503 首播资格。** 正常结算、主写已完成后恢复及历史回执重试均经过 `schedulePublish` 和同一 `publish`。最终回调核对选择、确认、打开实例及原参数、原布阵是否打开、当前槽会话和原 waiter，只派发一次原 101503。失败逐项释放本请求的序号。永久用例覆盖隐藏、原关闭重开、同名布阵被替换与会话改变，验证真实原监听首播 0 次、两个序号各释放一次、无关 waiter 仍在、已落盘战报 1905 可读。原丢包恢复和写后错误成功播放的路径仍有断言。 [派发门](../patches/lua/OfflineArenaTransport.lua#L224) [正常与写后恢复](../patches/lua/OfflineArenaTransport.lua#L289) [历史重试](../patches/lua/OfflineArenaTransport.lua#L318) [布阵实例绑定](../patches/lua/OfflineArenaUI.lua#L245) [永久用例](../tests/lua/offline_arena_test.lua#L549)
- ✅ **坏索引隔离。** 10103 逐项校验槽和人物绑定、索引和回执、ASCII 载荷及原 codec 内容并记录诊断。保留有效记录的原顺序和 int64 UID，全坏历史返回明确错误，原空历史继续返回空列表。永久用例先从真 OfflineProfile 读取一条实际原计算并提交的战报，再加入悬空索引，核对原 10103 仍列出该 UID、1905 正文逐字节一致。第二场也通过原求解提交，用来验证稀疏或重复索引及多个损坏类型下的并存记录，比较读前后档案文本。 [记录绑定检查](../patches/lua/OfflineArena.lua#L431) [逐项验证及顺序](../patches/lua/OfflineArena.lua#L517) [原 codec 行校验](../patches/lua/OfflineArenaTransport.lua#L185) [真战报永久用例](../tests/lua/offline_arena_test.lua#L673) [坏项与档案文本](../tests/lua/offline_arena_test.lua#L727)
- ⚠️ **Task 3 原 APK 待验。** 原桥对象和同名窗迟到 `OnClose` 的实际时序、布阵真正隐藏时的 `IsWindowOpen` 语义、原触摸和布局、原 native protobuf 缺省、冷启回放与主线程时延继续由根验收。逐条校验战报增加列表读时的解码和编码开销，纳入原机测量。 [验收约定](../docs/superpowers/plans/2026-12-08-arena-practice-chain-fixes.md#L26) [实现者宿主口径](codex-arena-practice-chain-report.md#L94)

### 代码质量

- **Critical** 无新增。
- **Important** 三项均关闭。补丁复用原消费入口、等待器和存档，按窗口、派发、读取三处收敛原缺陷，保留正常、丢包、主写失败及胜负回放用例。 [窗口代际](../patches/lua/OfflineArenaUI.lua#L143) [共同派发](../patches/lua/OfflineArenaTransport.lua#L224) [只读检查](../patches/lua/OfflineArena.lua#L517)
- **Minor** 两项保留。正式匹配防守 `level` 依原缺省暂挂，覆盖工具的 Bootstrap 整组静态判据留待全分支复核。 [匹配字段](../build/protocol-current.proto#L4160) [覆盖判据](../tools/rpc_coverage.py#L169) [实现者台账](codex-arena-practice-chain-report.md#L104)

**任务质量** `Approved`

### 核查记录

- 顺读固定修复包，针对原桥参数核对原窗 `OnInit`，并定向读复用宿主夹具。独立比较两个竞技宿主目录的文件名集合及逐文件 SHA256，91 个回转件全部相同。标准市集夹具目录含九个宿主回转件。110 项聚焦、0 跳过、45.72 秒为实现者记录，421 项标准为初版候选记录。 [夹具覆盖](../build/arena_practice_cached.py#L12) [实现者测试口径](codex-arena-practice-chain-report.md#L94)
