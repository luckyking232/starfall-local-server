# 战斗与副本进度契约

依据 134405 客户端 Lua、随包配置、多行协议和当前离线补丁做静态核查。覆盖清单里的 `implemented_local` 表示请求有路由，实际行为取决于场景、关卡类型和存档中已有的数据。下文验收样例是下一任务的预期，尚未运行。远征、历史肉鸽及历史活动有独立契约。

**建议下一步只接主线章节奖励 `FetchSceneChapterRewardReq`。** 原窗口给出解锁条件，`BaseChapter` 给出精确奖励，现有主线存档已记录通关与章进度。扫荡已能确定单次请求、客户端资格判断和消耗来源，普通掉落及活动倍率还缺服务端依据。

## 当前入口与已覆盖行为

| 当前入口 | 请求字段 | 成功响应、原消费者及离线范围 |
| --- | --- | --- |
| `GetSceneInfoReq` 1501 | `sceneTypes` repeated int32 | `sceneInfos` repeated `SceneInfo`。`AdventureService` 写入 `AdventureData`、刷新地图及红点，印章突破和潮汐深渊各有额外监听。`OfflineBootstrap` 是实际路由。场景未修改时 `{1}` 和 `{1,2}` 可以回放快照，其余按场景类型查本地存档。缺任一请求场景时整次失败。 |
| `GetChapterStageReq` 1502 | `chapterIds` repeated int32 | `sceneChapters` repeated `SceneChapter`，行包含 `chapterId`、`stages` repeated `StageInfo`、`stageOpenProgress`。`AdventureData` 会把 `stages` 转成按关卡 ID 查找的映射。离线四个单章快照是 `50000101/50000102/50000103/50000202`，其余读已存章节或当前章节。缺任一章时整次失败。 |
| `GetStagePrepareInfoReq` 1902 / `SaveStagePrepareInfoReq` 1906 | 读取 `sceneType`、`stageId`、`prepareStoreSceneType`、`guildWarCompensateUid` 均 int32，`extData` string，`quickBattle`、`simulate` bool。保存 `prepareStoreSceneType`、`leaderCardId` int32，`cardUid2Pos`、`buildUid2Pos` map<int64,int32>，`burstOrderSetting` repeated `BurstOrderSetting`。 | 读取响应的 `info` 等字段交给 `FormationService` 的布阵链。保存响应为空。离线有本地阵容读写。 |
| `PrepareBattleReq` 1901 | `sceneType`、`stageId`、`leaderCardId`、`prepareStoreSceneType` int32，`cardUid2Pos`、`buildUid2Pos` map<int64,int32>，`extData` string，`specialArray` repeated `BattleArrayData`，`arenaOpponentUin` int64，`arenaForceRank`、`quickBattle`、`simulate` bool，`burstOrderSetting` repeated `BurstOrderSetting`，`guildWarData` `GuildWarBattleData`。 | `initData` `BattleInitData`、`initMd5` string。原 `BattleService.DealPrepareBattleRsp` 启动战斗。离线通用路径按 `BaseStage` 取地图、时限和首个怪物组，支持配置类型 1/2，强制 `quickBattle=false`，按 `cost` 扣库存。可备战的配置比实际有完整进度的场景多。 |
| `ChallengeStageReq` 1503 | `seqId` int64，`stageId`、`sceneType`、`costTime` int32，`win`、`abort` bool，`battleData` `BattleCompleteData`，`clientVersion`、`initMd5` string。 | `stageId/sceneType/win/info/currentChapter/FirstItemDrops/itemDrops/battleData/level/exp/firstPass/nextInitData/extData/activityDrops`。战斗结果页分开显示首通、常规及活动掉落，`AdventureMgr` 消费 `info` 并在胜利后重读场景，资源本还重读章节。通用离线路径按战斗 `seqId` 去重，首次胜利发 `first_reward`，`itemDrops/activityDrops` 为空。主线剧情型关卡走单独结算，按场景与关卡去重。 |
| `FinishPlotReq` 1122 | `plotId` int32，`stepIds` repeated int32，`skip` bool。 | `plotId/stepIds/skip/rewards`。离线按 `BasePlotReward` 与已领步骤保存剧情奖励。剧情步骤奖励、关卡首通和章节奖励各有自己的进度键。 |

来源见 [RPC 覆盖与冲突](codex-rpc-coverage-current.json#L45)、[战斗协议](../build/protocol-current.proto#L1338)、[场景协议](../build/protocol-current.proto#L7957)、[实际场景及章节路由](../patches/lua/OfflineBootstrap.lua#L289)、[客户端场景监听](game-source-134405/AdventureService.lua#L3)、[结果后刷新链](game-source-134405/AdventureMgr.lua#L16)。

- **主线（1）已有本地通关闭环。** 胜利首次发奖，写 `passedStages`、`stageInfos` 和章节快照，按 `BaseStage.next` 前进。章末先保存旧章，再由 `BaseChapter.next/pre` 写下一章的起点。原协议允许 `currentStage=0` 表示本章全通且暂无下一可用章。当前补丁的过章校验查关联配置，完整 `open_condition` 求值仍有缺口。通用备战也缺统一的场景开放和前置关卡校验。 [备战与剧情结算](../patches/lua/OfflineBattle.lua#L434) · [主线章间推进](../patches/lua/OfflineBattle.lua#L255) · [通用结算](../patches/lua/OfflineBattle.lua#L654)
- **日常资源本（11–16）有配置和通用战斗底座。** `BaseDailyDungeon.chapter_id` 驱动地图批读，地图用 `stageOpenProgress`、关卡记录和等级条件呈现状态。例 `50000301/50130101`，金币首关的 `cost` 是 `1:21000004:10`，`sweep_type=1`，`challenge_num=-1`，怪物组 `50230401`。`50130102` 还要求等级 10。现有章节查询依赖已存数据，通用结算只在 `scene.currentChapter` 命中时保存该章记录，并在第一次结算时可能临时创建场景。补首进入口、按配置投影开放进度、保存各章，以及拿到正常产出的证据，分别是独立工作。尤其要验证失败记录不会混入 `SceneChapter.stages` 后被原 `GetPassedStageInfo` 当作已通过。 [资源地图开关](game-source-134405/DailyMapWindow.lua#L197) · [金币本配置](game-source-134405/BaseStage.lua#L20857) · [章节记录消费者](game-source-134405/AdventureData.lua#L54)
- **常驻爬塔（2）有局部快照和可备战实例。** 既有测试用例明确覆盖 `50120101`（怪物组 `50220101`、无体力扣费）。原 `TowerWindow` 批读地图多个章节，用 `currentChapter/currentStage` 决定跨图，并从下一章 `open_condition` 显示等级门槛。`50000201 → 50000202` 的配置对应 `50120105` 通关加等级 8，下一章从 `50120201` 开始。通用结算可写当前章的首次胜利，但自动跨章函数只接受主线类型。补齐塔章查询、受门槛约束的跨章和塔章奖励要分别验收。 [既有备战用例](../tests/lua/offline_battle_general_test.lua#L273) · [塔地图与关卡批读](game-source-134405/TowerWindow.lua#L20) · [塔章配置](game-source-134405/BaseChapter.lua#L1214)
- **任务进度当前只接战斗消耗。** `OfflineProgress` 从成功 `PrepareBattleReq` 对应的 `BaseStage.cost` 产生任务事件 `400`，用请求名、档案会话和消息序号去重；`OfflineTasks.record_event` 累计已匹配的任务条件。`ChallengeStageReq`、章节领奖和扫荡均无专用事件桥接。战斗累计胜利、击杀等本地详情数据和任务计数应独立核对。 [消耗事件](../patches/lua/OfflineProgress.lua#L113) · [事件应用](../patches/lua/OfflineTasks.lua#L796)

## 未接入的战斗邻接请求

下表除协议独有的 `GetChallengeRecordReq` 外，在覆盖表中均无本地处理器。字段类型与编号由多行协议确认，带 `[]` 的字段为 repeated。`ItemTuple` 的字段是 `tupleType/itemId/count` int32、`uid` int64。 [相关消息编号](../build/protocol-current.proto#L2307) · [奖励元组](../build/protocol-current.proto#L3873)

| 请求 | 字段与原响应消费者 | 证据边界 |
| --- | --- | --- |
| `GetOpenStagesReq` 1507 | `stageIds` int32[] → `openStageIds` int32[]。`AdventureService.GetOpenStagesRsp` 空监听，实际由 `ItemGetTipsWindow` 等来源跳转回调按返回 ID 填充列表。背包物品、印章和徽章提示走该链。“已通关”条目可在发送前直接加入。 | 可先覆盖已有进度的主线开放查询。已通关与当前已开放是两个状态。主线过去章节及当前章边界可对照 `GetMainPlotStageIsOpen`，地图还消费 `currentStageOpen`。其他类型需要各自的章进度和开放窗口，缺数据的类型应显式留待后续核对。 [来源跳转消费者](game-source-134405/ItemGetTipsWindow.lua#L115) · [阶段开放与通关判断](game-source-134405/AdventureData.lua#L141) |
| `FetchSceneChapterRewardReq` 1506 | `sceneType/chapterId` int32 → `sceneType/rewardedChapter` int32、`rewards` `ItemTuple[]`。原 Service 更新 `AdventureData.SaveRewardedChapter` 并弹奖励，`PlotRewardWindow`、`TowerRewardWindow`、`RewardShowWindow` 发请求。 | 原主线窗口选下一个未领章节，检查指定 `chapter_reward_stage` 已通过。塔章窗口同读 `chapter_reward`，按塔场景进度展示领奖。主线与塔有独立 `rewardedChapter`；它表示该章及之前均已领取。 [主线领奖窗口](game-source-134405/PlotRewardWindow.lua#L28) · [塔章领奖窗口](game-source-134405/TowerRewardWindow.lua#L38) |
| `FetchSceneStageRewardReq` 1508 | `stageId` int32 或 `stageIdLst` int32[] → `stageId` int32、`rewards` `ItemTuple[]`、`rewardedStages` int32[]。`TideDungeonService` 单领/批领，监听弹奖励，`TideRewardWindow` 批领回调用全量 `rewardedStages` 更新 UI。 | 潮汐深渊类型 61–63。奖励窗口直接按 `BaseStage.first_reward` 展示数量，用 `BaseChapter.stages` 内顺序和 `currentStage` 判已通过，`0` 表示本章全通。可证实奖励展示及领取状态结构；要与深渊场景状态、`maxStageId`、周轮换及首通自动发放隔离。混合列表、重复 ID 或一半不合格时的服务端处理仍待证。 [潮汐领奖发送与消费](game-source-134405/TideDungeonService.lua#L30) · [潮汐批领条件](game-source-134405/TideRewardWindow.lua#L35) |
| `SweepStageReq` 1509 | 只有 `stageId` int32 → `stageId/level/exp` int32、`rewards/activityDrops` `ItemTuple[]`。`SweepService` 推送 `SWEEP_RESULT`，霜冻与潮汐另有刷新。原窗口每次收到结果才发送下一次，升级、已达材料目标或次数上限会停。 | 普通入口按 `BaseStage.sweep_type=1` 与已通关判断，`cost` 为单次消耗依据。按次或按需求是客户端循环，单条请求无次数或目标物品字段。特别场景须另证。当前无扫荡交易、失败条件、实际掉落或任务事件。 [扫荡服务](game-source-134405/SweepService.lua#L3) · [连续扫荡消费者](game-source-134405/SweepWindow.lua#L282) |
| `ActivityGetStageDropMultiReq` 10825 | `stageId` int32 → `stageId` int32、`dropMultis` `DropMulti[]`。详情、扫荡和部分领主窗口读取倍率与剩余次数。 | 客户端有预览与显示合同，服务器活动配额、扣次、倍率与实际活动掉落仍待证。 [倍率协议](../build/protocol-current.proto#L389) · [详情预览消费者](game-source-134405/DungeonInfoWindow.lua#L491) |
| `ExitStagePrepareReq` 1907 | `sceneType/guildWarBossIndex` int32 → 空响应。`FormationService` 空监听，已查的实际入口是公会战布阵及补偿窗口。 | 关联公会战占位生命周期，对主线、日常本和爬塔无独立收益。 [退出布阵实际入口](game-source-134405/FormationWindow.lua#L3150) |
| `GetBattleRecordReq` 1905 / `GetChallengeRecordReq` 1505 | 1905 `battleUid` int64 → `record` `BattleRecord`，真正回放由竞技场等调用方回调消费，`BattleService` 全局监听为空。1505 `stageId` int32 → `stageId` int32、`cardIds` int32[]、`opRecord` bytes，覆盖清单为协议独有，目标客户端树未找到发送者。 | 离线结算去重缓存按 `seqId`；复用为 `battleUid` 回放需另有协议及对应记录来源。 [回放响应协议](../build/protocol-current.proto#L1474) · [回放回调](game-source-134405/ArenaRecordWindow.lua#L59) |
| `GetSceneRankReq` 1515 | `sceneType/startIndex` int32 → `sceneType/startIndex/myRank/rankRatio/totalRank` int32、`members` `SceneRankMember[]`。`RanklistService` 写排行榜数据，排名窗口区分主线与塔。 | 本地可读自身进度，排行榜条目与排名需服务端榜单依据。 [排行榜协议](../build/protocol-current.proto#L8123) · [排行榜消费者](game-source-134405/RanklistService.lua#L1) |

### 掉落与奖励来源

`BaseStage.reward_show` 是掉落预览。原 `GetStageRewardShow` 把四段数字解释成 `type/itemType/id/tipsType`，没有数量字段。例如 `50130101` 的 `2:1:21000003:1` 是金币预览，末尾 `1` 是提示类型。该关的 `drop_reward={22030101}`、`drop_reward_activity={22130101}` 指向掉落组。针对本次客户端配置未找到能解析这两个引用的组表及执行规则。固定掉落、概率、保底 `bottomMissCount`、倍率和失败扣次的细节均待服务端依据或实测。 [预览解析器](game-source-134405/Util.lua#L613)

首通 `BaseStage.first_reward` 和章节 `BaseChapter.chapter_reward` 各自有实际的三段元组 `tupleType:itemId:count`。例 `50110109` 首通有 `1:21000001:200`，该关是 `50000101` 章节奖的通关条件，手动章奖对应 `1:21000001:500`。通关页面读 `FirstItemDrops/itemDrops/activityDrops`，章节窗口按 `chapter_reward` 显示并走领奖 RPC。扫荡需要真实产出依据后才可写入库存。 [章末首通配置](game-source-134405/BaseStage.lua#L337) · [第一章章节奖励](game-source-134405/BaseChapter.lua#L2)

## 下一任务及验收样例

只实现主线 `FetchSceneChapterRewardReq` 1506。以主线场景现有通关状态与 `BaseChapter.chapter_reward_stage` 检查可领性，以原窗口选择的下一个未领章节作为本地顺序约束。使用 `BaseChapter.chapter_reward` 的实际元组，在单笔持久事务里写库存、`scene.rewardedChapter`、场景脏标记及可重放的领取结果。真实服务端如何处理越序、重传与错误优先级缺少抓包。协议列出 `1408` 已领取、`1409` 章节未通关；同一传输请求重放返回同一结果、新序号重复领取失败，可作为离线验收约定。 [原章奖选择顺序](game-source-134405/AdventureMgr.lua#L100) · [协议错误枚举](../build/protocol-current.proto#L2951) · [本地事务](../patches/lua/OfflineProfile.lua#L247)

| 样例 | 可复核的预期结果 |
| --- | --- |
| 第一章末关 `50110109` 尚未通关，当前恰为该关且已开放，请求 `{sceneType=1,chapterId=50000101}` | 请求失败，库存、`rewardedChapter` 和章节进度完全一致。 |
| 第一章末关成功后，主线已进入 `50000102` 的 `50110201`，原 `rewardedChapter=0`，走 `PlotRewardWindow` 领取 `50000101` | 返回 `{sceneType=1,rewardedChapter=50000101,rewards=[(1,21000001,500),(1,21000003,20000),(1,21010001,10000)]}`。按点击前余额分别增加 500、20000 和 10000，保持当前关 `50110201`。回包让窗口刷新，背包同步可读到新余额。 |
| 将上一个成功请求按原消息序号重放，再用一个新序号请求同一章节，再冷启动读 `GetSceneInfoReq({sceneTypes={1}})` | 同序号得到原响应，新序号重复领取失败，余额只增加一次。冷启动读到 `rewardedChapter=50000101`，包括旧原始快照可用的档案。 |
| 已通首两章且尚未领章奖，直接请求 `50000102`；或传 `sceneType=2` 但请求 `50000101` | 按约定拒绝两种请求。原主线窗口继续定位 `50000101`，各场景状态与余额一致。 |

也应覆盖终章条件 `currentStage=0` 的合格档、旧档已经维护 `rewardedChapter` 的重复请求，以及在一笔奖励元组校验失败时整笔回滚。优先复用原窗口与背包同步链做验收。塔章、资源本、深渊和扫荡后续可按上表独立验收。
