# 原远征缺证边界独立复审

基线 `b7d14598a1f17a0d89b6c0af12aa2652a2080cde`，候选 `e0c2af2f4228cf359b79a7c1f608dffbf5dc08f1`。

## 规格复审

**符合。** 冻结配置中的 `BaseExpedition` 引用两组章 ID，所查同版 `BaseChapter`、`BaseStage` 和分表缺对应原章关。`BaseExpeditionMap` 提供地图和队伍容量，波次、怪物分配、轮换和结算规则待补证。`BaseExpeditionReward` 提供星数门槛，实际奖品待补证。现有本地归档清单及种子文件名未检出 `10701/110701` 或 `10703/110703` 对应记录。代码中的读取计划列出 `10701`，现有清单未显示该请求的真实回包。 [远征引用](game-source-134405/BaseExpedition.lua#L2) [领奖协议](../build/protocol-current.proto#L5349)

- 移除启动的实验初始化、50900101–50900104 注入、主线关卡波次配置注入、30 日远征周期和编队、完赛包装。旧 `expedition`、`expeditionPrepare`、`expeditionRuns`、`expeditionResults`、`battlePrepares`、交易回执、物品和角色继续由原存档保存。专项回归的冷启核对针对历史远征字段。请求前后还比较主档、备份及另一槽位的字节和 revision。 [启动调用](../patches/lua/OfflineBootstrap.lua#L107) [历史回执夹具](../tests/lua/offline_expedition_test.lua#L124)
- 场景 6 的编队读取、备战和结算，以及独立信息查询和领奖，在能量时钟前返回 `-1000`。场景 6 的结算在读取旧成功回执前停止，首次及重送均无成功字段或 `nextInitData`。原 `Net` 失败分派关闭等待窗。主线编队、无掉落组关卡以及霜冻仍走各自原有分支。 [Bootstrap 入口](../patches/lua/OfflineBootstrap.lua#L705) [结算分支](../patches/lua/OfflineBattle.lua#L691) [原换波消费者](game-source-134405/BattleService.lua#L158)
- 基线按请求临时生成旧地图标记 `76900001` 和格 `75900001`，未建立这两项的存档写入。候选仅发布有冻结配置的派遣事件 `76201103`。原 `GetManorInfoRsp` 在解析新列表前清空已有事件。复审进程内加入一条旧事件缓存及一条额外存档字段，再调用现有查询、原响应消费者及旧触发请求，确认缓存清除、字段原值保留、旧触发拒绝且模块级 revision 未增加。 [探索回包](../patches/lua/OfflineExploration.lua#L211) [原缓存重置](game-source-134405/AbyssExploreService.lua#L280)
- 覆盖台账将两个独立远征 RPC 记为 `disabled_evidence`，三个共享 RPC 记为 `implemented_partial`。当前统计为原调用 296、完整本地 103、部分 14、缺证禁用 3、未路由 176。此次只验收远征缺证边界。原版远征的自然探索入口、章关、波次、轮换、星数和奖品仍待证。 [覆盖记录](rpc-coverage.json)

## 质量复审

**Approved。** Critical 0，Important 0，Minor 1。

- **Minor，实施报告中的正对照措辞容易误读。** 第 25 行建议把「霜冻首场走真实战斗内核」改为「霜冻首场由宿主的无界面 Lua 运行环境，通过原 `BattleMgr.InitBattle` 和求解器兼容适配产生战果，实际离线结算处理器随后完成结算与回执重读」。主线正对照也使用宿主 Lua 与夹具。远征专项走原 Lua 的 `Net`、`MsgWaiter` 及各 Service，消息编解码由现有宿主替身提供。原 APK 的 C#、原生 protobuf、浮层宽度及返回交互仍由设备验收。 [实施报告](codex-expedition-original-boundary-report.md#L25) [霜冻宿主调用](../tests/lua/offline_frost_test.lua#L161) [主线宿主调用](../tests/lua/offline_battle_general_test.lua#L155)

独立复审实跑 `git diff --check` 通过。旧探索事件探针在受控 Lua 5.4 执行，输出 `STALE_EXPEDITION_EVENT_NOT_PUBLISHED_OR_MUTATED` 和 `OFFLINE_EXPLORATION_LUA_OK`，退出码 0。实施报告记载聚焦 110 项、完整 340 项及最后一次远征专测 11 项通过，复审未重跑这些套件。候选尚未部署。本次复审仅写入此报告。
