# 战斗掉落缺证暂挂

基线 `00054202019888280dc5043a5d0961512e53c817`。与已独立批准的 `6986cf62af9b8ef42ca586634fc187f297594d1b` 比较，差异仅在状态和计划文档。

## 原版入口与配置

- 备战是 `PrepareBattleReq` 1901，响应 101901。原编队窗口调用 `BattleService.PrepareBattleReq`，Service 补 `prepareStoreSceneType`。资源关走 `Net.Send` 的通用调用，无专属错误回调。成功监听才调用 `BattleMgr.InitBattle` 或进入剧情后再开战，并记录相应副本刷新。 [协议](../build/protocol-current.proto#L1338) · [编号](game-source-134405/Proto.lua#L343) · [原编队发送入口](game-source-134405/FormationWindow.lua#L3087) · [原 Service](game-source-134405/BattleService.lua#L23)
- `ChallengeStageReq` 1503 携带 `seqId/stageId/sceneType/win/battleData/abort`。响应 101503 分别载有 `FirstItemDrops/itemDrops/activityDrops`。原 Service 的成功监听更新进度并开战果界面，战果界面从实际回包读取这三类收益。 [协议](../build/protocol-current.proto#L1405) · [编号](game-source-134405/Proto.lua#L277) · [结算发送与分发](game-source-134405/BattleService.lua#L99) · [战果列表](game-source-134405/BattleFinishWindow.lua#L547)
- 冻结金币关 `50130101` 属场景 11，原体力消耗 10，首通 `21000002×1`，普通组 `22030101`、活动组 `22130101`，怪物组 `50230401`。其金币预览 `2:1:21000003:1` 的末位是提示类型。冻结关 `50151001` 属场景 72，消耗 40，只有普通组 `22051001`。主线 `50110102` 消耗 5，固定首通奖中有 `21000001×200`，没有两种掉落组。 [金币关](game-source-134405/BaseStage.lua#L20857) · [普通组关](game-source-134405/BaseStage.lua#L26128) · [主线关](game-source-134405/BaseStage.lua#L43) · [原预览解析器](game-source-134405/Util.lua#L613)
- 归档证据未定位到上述组的分配表或抽样执行规则。本任务只落实暂挂边界。数量、抽选、倍率、保底、失败经济规则仍待核对。 [战斗契约](codex-battle-progress-contracts.md#L40) · [既有实现审计第 6 项](codex-implemented-rule-boundaries.md#L35) · [缺证台账](../docs/original-rule-gap-register.md#L20)

## 请求与写盘边界

- 两个请求在通用战斗分支共用 `BaseStage.drop_reward/drop_reward_activity` 判断。普通组与活动组并存时，原因列第一个普通组。仅有活动组时列第一个活动组。例如「缺普通掉落组22030101分配表」和「缺活动掉落组22130101分配表」。保留新请求的关卡场景及已备战记录一致性校验。 [组判断](../patches/lua/OfflineBattle.lua#L133) · [备战](../patches/lua/OfflineBattle.lua#L464) · [结算](../patches/lua/OfflineBattle.lua#L691)
- Bootstrap 将原体力同步函数交给这两个处理器，只有经只读核验的通用新请求才进入原同步和消费。暂挂在任何扣费、序号递增、存档 mutator、首通奖、关卡进度、任务事件和回执写入之前返回 `-1000`。到期体力状态下，检查过主档、备份、独立槽位的原始字节，以及活动槽位和冷读取 revision、库存、回执、通知与任务事件。剧情、霜冻及实验远征各走既有路径。 [Bootstrap 分发](../patches/lua/OfflineBootstrap.lua#L679) · [磁盘断言](../tests/lua/offline_battle_reward_evidence_test.lua#L210)
- 通用结算先恢复 `battleResults`，也读取带真实结果的 `processed_battles` 及 `processed_transactions`。只有已处理标记而找不到结果时沿用缺首次结果的错误。当前基线通常把结果存于 `battleResults`，单独携带结果的旧回执是兼容夹具。原内存 `prepareResponses` 同样优先。重放直接返回旧数据，跳过新的体力归档、任务事件和成功库存同步。旧备战无已结算回执时走新结算暂挂分支。 [回执查找](../patches/lua/OfflineBattle.lua#L143) · [存档事务](../patches/lua/OfflineProfile.lua#L247)
- 沿用现有错误响应与延后显示的具体原因。原 `MsgWaiter` 用序号消费等待并关掉等待窗。原 `Net` 在非成功分支不调成功监听或回调，集成用例实测了不开战、不弹战果、不记任务与无背包通知。宿主夹具使用原 `BattleService`、`FormationMgr`、`Net`、`MsgWaiter`、配置和本地处理器，在 Lua 5.4 下用表传输、定时调度和窗口观察桩代替本机 protobuf、LeanTween 和 Unity 渲染。没有增加客户端钩子。 [原等待处理](game-source-134405/MsgWaiter.lua#L97) · [原 Net 分支](game-source-134405/Net.lua#L44) · [具体提示调度](../patches/lua/OfflineBootstrap.lua#L671)
- 覆盖台账两项均计入 `implemented_partial`，并写入配置及已支持路径备注。296 个原客户端请求中 105 项完整本地、9 项部分、1 项因缺证禁用、181 项未接入，已路由仍为 115 项。 [分类与备注](../tools/rpc_coverage.py#L109) · [冻结源码台账回归](../tests/test_rpc_coverage.py#L308)

## RED

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py -k 'battle_reward_evidence or real_sources_generate_current_ledger' --tb=short --basetemp=build/pytest-battle-reward-boundary
```

普通沙箱启动 Lua 5.4 返回 `WinError 623`。相同命令受控提权，夹具连通后基线退出码 1。

```text
both-prepare expected -1000, got 0; energy=6, revision=16, first/normal/activity=0/0/0
normal-prepare expected -1000, got 0; energy=6, revision=16, first/normal/activity=0/0/0
activity-prepare expected -1000, got 0; energy=6, revision=16, first/normal/activity=0/0/0
direct-win expected -1000, got 0; energy=16, revision=15, first/normal/activity=1/0/0
direct-loss expected -1000, got 0; energy=16, revision=15, first/normal/activity=0/0/0
direct-abort expected -1000, got 0; energy=16, revision=15, first/normal/activity=0/0/0
old-prepared-challenge expected -1000, got 0; energy=16, revision=15, first/normal/activity=1/0/0
result-replay and prepare-replay: /mem/StarfallOffline/default/profile.json bytes: expected true, got false
processed-replay expected 0, got -1; energy=16, revision=14, first/normal/activity=0/0/0
ledger: implemented 107 != 105, partial 7 != 9
11 failed, 4 passed, 43 deselected in 6.34s
```

原金币关夹具保存 15 点体力并将恢复时刻设为当前，基线备战先恢复 1 点，再扣 10 点并存档。只引普通组的真实关从 45 恢复至 46 并扣 40。活动组隔离用例保留原金币关配置和真实活动引用，只移除夹具的普通组字段。两种重放在基线虽可回包，实际请求仍触发了独立体力写盘。

## GREEN 聚焦

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_frost_lua.py tests/test_offline_expedition_lua.py tests/test_offline_chapter_rewards_lua.py tests/test_offline_seals_lua.py tests/test_offline_seal_ui_lua.py tests/test_offline_energy_lua.py tests/test_offline_progress_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-battle-reward-boundary
```

```text
........................................................................ [ 70%]
..............................                                           [100%]
102 passed in 15.74s
```

新增 15 个实际 Bootstrap 路径用例。无组主线从 4 点自然恢复到 5 点后扣至 0，成功开战并记录一次 5 点消耗事件。首次结算按原表发放固定首通并在原监听进入战果窗口。当前未到恢复时刻且余额 4 的样本保留 `材料不足：21000004`。另覆盖新备战三种引用形态、活动槽位互斥、直送胜负和主动退出、已有备战但无结算、新旧回包和场景不匹配。霜冻、剧情、章奖、印章和既有远征测试一并通过。

## 完整标准测试

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-battle-reward-boundary
```

受控运行，退出码 0。

```text
........................................................................ [ 25%]
........................................................................ [ 50%]
........................................................................ [ 75%]
........................................................................ [100%]
288 passed in 74.22s (0:01:14)
```

## 提交、自审与待核对边界

- 提交 `5e404fe22429a3892a5605ab4799ad1fe677011d`。核对了基线至提交的实际差异，包含 Battle／Bootstrap、覆盖台账生成器和四个测试文件。提交范围 `git diff --check` 退出码 0。根状态、缺证总台账、任务简报、原资源和设备由主代理的独立工作范围管理。
- 自审沿两条原 RPC 核对次序。通用新请求先验证阶段与场景、查缺证组，再按现有时钟与费用处理。通用旧回执走只读回放，首通和空掉落历史原样交回客户端。已备战未结算的旧档仅暂挂，待取得原服依据再核对后续补偿或处置。
- 阶段 7 仍需复核通用时钟和持久幂等。合法新备战的自然恢复、扣费保存和任务记账仍分步执行，暂挂和重放的零写证据仅适用于本报告测得的路径。内存 Prepare 回包只覆盖当前进程，跨重启重发、提交后任务记账失败以及失败事务中的时钟更新边界仍待复核。原剧情、霜冻、实验远征的时钟和重放语义留在各自处理器中。
- 本次验证为宿主 Lua 与实际磁盘存档。设备包、原生 protobuf 和警告框渲染待独立规格与质量评审后按部署流程验证。实验远征的原版化另列待收口。
