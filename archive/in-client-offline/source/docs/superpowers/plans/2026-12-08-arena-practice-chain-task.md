# 荣耀之地原 NPC 对练与战报 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** 沿原竞技窗口与原PvP请求链实现玩家明确发起的本地NPC对练、真实双方战果、攻防布阵、NPC详情和可冷启的真实战报回放；持续推进原七阶段，不以对练替代未完成的完整竞技或完整游戏。

**Architecture:** 领域状态与UI/调度分离，原1901后自动1503在原等待器下异步跑已验原求解器。原native codec验证完成战报后只提交一份ASCII载荷和一次不可变索引，原窗口负责首播、结果、时间轴和回放。未知原计次、排位与赛季运营分支明确暂挂。

**Tech Stack:** 原134405客户端/协议/窗口、Lua、OfflineProfile、已审原PvP隔离求解器、pytest及原Android实机。

## Global Constraints

- 用户最新：“保持原版要求，缺证据的分支暂挂，最后集中核对”。原NPC模拟获授权，缺计次证据不另造五次本地配额、每天重置、永久正数、买次或假排行榜。明确“本地NPC对练 · 不计场次、不参与排位”；原排名/次数/奖励数据保留只读，具体暂挂，不把对练记录写成正式场次、荣誉、任务或邮件。
- 对手配置模板可为已证50300101四卡，固定本地强度/名单属于明示NPC替代，不能称原服务器机器人组或真人。原战斗帧、技能、胜负、伤害和回放由原核心，不手判胜、不用solver_control。
- Task1已合格：e608c337b335c7a2bfabae6f3fe11d72d90062ce，88聚焦/404标准0skip、独立Approved，原APK两整局1271胜/1270负及六边界通过；大于2^53整数及完整原战报已跨codec对照。见outputs/codex-arena-solver-native-acceptance.md及codex-arena-native-codec-compare.md。不得回到已拒9b34514。
- 原物理模块341个/19,438,731B；用tools.arena_runtime_assets及来源SHA交付，不能把补54的宿主规范化字节投APK，也不能复制研究脚本当生产或依赖主机solver。原码只读，不改原APK/AB/CA/网络环境。
- 已知性能边界：原APK初次init231ms、最大UI间隔262ms，10ms是让出预算而非硬实时。接线测模块初始化、单帧、native编码及存档时延；用合适的加载/预热时机处理，不能改原伤害/帧/技能来掩盖。未测不得声称不卡。
- 仅一名新实现者改生产；根负责STATE/SDD、原生部署验收。默认复用事务/原PVE和历史桥，不把无关大模块复制/重写。新增代码先RED、固定提交独立规格+质量复审再部署，原SDK支付继续明确禁用。
- 资产provider、完整本地模式及原界面标识必须一起可交付，原生验收不依赖外部电脑服务。首次原Avatar/窗口懒加载延迟保留生命周期，未初始化资源不能提前缓存。

## Task 2: 原NPC对练完整已证请求链

执行基线由根启动消息指定；本简报建立在e608合格组件上。以下接口可按原源码最小调整，变更须说明依据，不能以空响应或快照替代真实行为。

## 文件职责与接口

| 文件 | 实施责任 |
|---|---|
| `patches/lua/OfflineArena.lua` | 槽位级领域状态、配置校验、NPC 镜像、候选和版本、攻防布阵、备战输入与战绩索引。依赖已初始化的 `OfflineProfile`、纯配置读取和构建角色单位的共有逻辑。领域层不调 Unity、窗口、Timer 或 `Net`，无真实服务器能力。 |
| `patches/lua/OfflineArenaUI.lua` | 原窗口的本地标签、原竞技与日程入口的本地状态、NPC 头像入口、原奖励说明页的只读状态及失效请求的窗代际。延续已有延迟挂载模式，不提前 `require` 窗口并缓存未初始化资源。 |
| `patches/lua/OfflineBootstrap.lua` | 实例化依赖、按 scene 或 UIN/启动来源分派、由主 Lua 做原 protobuf 编解码、在原等待器下启动与调度 1503 job、提交后派发原回包。其它原来的 PVE/公会/好友/事件路由保持各自语义。 |
| `patches/offline.lua` | 仅登记新增模块和最少原窗口 hook。求解器物理原字节、白名单和读取沿 Task 1 通过验收的方式接线。 |
| `patches/lua/OfflineBattle.lua` 或已批准的共有单位模块 | 优先复用准确的卡 UID、技能顺序、时装、徽章与最大生命计算。现有 builder 若仍是闭包，窄导出或提取双方共同的部分并保留 PVE 调用方式，避免复制整份战斗模块、动 fixture 或把两套成长规则混成配置猜测。 |
| `patches/lua/OfflineProfile.lua`、测试与覆盖登记 | 默认复用 `settle_once` 与主备恢复，不为本任务重写保存层。推荐先实现单一 ASCII 战报载荷。若体积测量迫使引入独立文件再论证提交索引。建议新增 `tests/lua/offline_arena_test.lua` 与 `tests/test_offline_arena_lua.py`，用实际原 Service、Waiter、原 Window 分支和真 Profile。实际新连通路径在覆盖表中逐项登记为完整或部分，缺证登记随正式施工复核。 |

建议公开小接口 `Arena.new({store,slot,session,config,buildUnit,clock})` 返回 `arena`。读投影用 `arena.handlers[requestName](../../../outputs/msg,head,context)`，不持有调用者会修改的存档/配置引用。攻击准备单独用 `prepare(msg,head,context)` 返回一次冻结快照及 wire 所需数据。1503 分为 `claim_challenge(msg,context)`（纯检查并生成当前进程 job 绑定，或返回可核对历史回执）、`commit_challenge(claim,validatedResult)`（同步短事务）和 `read_record(battleUid,context)`。领域层的 `context` 是内部上下文，服务端协议中没有这个字段，至少包含选中的槽、当前 `transactionSession`、本地竞技窗口/匹配代际和原请求序列。领域错误携带明确原因，桥负责把合适的已有原错误码或 `-1000` 交原等待器并给即时短提示。

Task 1 使用 `Solver.new({read_module,clock})`、`solver.start(initData)`、`task.step({maxSteps=32,maxSeconds=.01})`、`task.cancel(reason)`。step 阶段返回 `pending/complete/failed/cancelled`、可选 `result/error/stats`。使用前以获准实现重验字段与校验边界。达到单批 maxSteps/maxSeconds 时返回 pending 并让出，不判失败。真正的整体技术守卫或已校准的整体 deadline 超限才失败并释放等待。短处置阶段不替换求解器、不调用 `solver_control`。 [Task 1 报告](../../../outputs/codex-arena-solver-report.md)

## 原 RPC 路由及窗口边界

| 原 RPC request → response | 具体接线与字段 |
|---|---|
| **10101→110101 ArenaGetAll** | 原旅程竞技切页、`CurrencyReturnWindow.jumpArena`、ArenaWindow.OnInit 都走它。在当前明确的本地对练上下文返回原协议形状的 NPC 候选投影，模式与窗口代际由本地桥管理。内部位置只作原选择协议的键，UI 不显示榜位。直接在对练视图隐藏原次数、购买、CD、赛季日期和结算红点。协议缺省 `fightNum` 只作解码结构，禁止依据它推进对练或把 0 当成实际剩余次数。原运营区继续显示「原计次与排位结算待核对」。普通归档 `arenaInfo` 原样保存且不作为真人名单。活动日程若显示入口，使用同一对练与待核对标记，其余日程沿当前行为。 |
| **10102→110102 ArenaGetMatch** | 原刷新 `isRefresh=true`。对练上下文查看同一槽当前固定本地 NPC 名单，投影顺序和位置键与选择视图一致。刷新只是重新读取该名单。原真人匹配以及未知轮换算法暂挂。 |
| **10112→110112 ArenaGetOpponentFormation** | 现版原客户端只填 `opponentRank`。本地对练限定显式进入该模式并点击某个候选，以现用协议的 rank 字段传其固定候选位置键。绑定实际显示的 NPC `fightUin` 和阵容版本，回复 `formation:BattleFormation,opponentRank,fightUin,isChange,matchInfo`。列表变化时拒绝过期目标并刷新给用户重选。原排位 `5407/5408` 强制改挑战名次规则留在待核分支；对练不会静默用另一 NPC 替换。 |
| **1902→101902 GetStagePrepareInfo / 1906→101906 SaveStagePrepareInfo** | 1902 只在 `sceneType=5, prepareStoreSceneType=5` 进入竞技。当前冻结原 FormationMgr 将对手 rank 填成 `stageId`，旧 proto 注释为 0，按实际发送行为并用设备抓包校准。StagePrepareInfo `uid=5,sceneType=5,stageId=本次rank`，含两个 map、队长、总攻顺序与原数组结构。1906 的 `prepareStoreSceneType=5` 保存独立攻击布阵，逐 UID/格/类型核验。不能加载公共槽 10000 的主线 fixture。原 1906 是真实保存请求，正常回包为空，客户端也可在 1901 带最终布阵。缺合法站位时干净返回可编辑布阵，真正开战要求至少一张卡。 |
| **1901→101901 PrepareBattle / 1503→101503 ChallengeStage** | 1901 路由先识别场景 5 并验证本地对练窗口的一次有效确认，使用 `stageId=目标rank,arenaOpponentUin,arenaForceRank,prepareStoreSceneType=5,cardUid2Pos,buildUid2Pos,leaderCardId,burstOrderSetting`。冻结 `BattleInitData`，成功仅回 `initData,initMd5`，未知原 MD5 构成先沿已核原服务消费，并在原生抓该字段，不编 MD5 算法。原 BattleService 收包立刻发 1503，`win=false,battleData={initData},clientVersion` 是原初始请求形状。1503 完成后回 `sceneType=5,stageId,win,battleData`，其他真正消费者需要的原字段依 native round-trip，空奖励列表只表示本地这场无掉落。原 BattleControl.Stop 读取缓存并用 BattleFinishWindow，开始播放前本地已经有权威结果，播放结束无第二次结算请求。 |
| **10117→110117 ArenaGetAllDefense / 10106→110106 ArenaSetDefense** | `formationType=0` 是竞技防守。原 `ArenaDefenseFormation{level,cardUid2Pos,buildUid2Pos,arenaMapId,leaderCardId,burstOrderSetting,formationType}` 独立于攻击槽。服务收发使用 wire 防守坐标。原服务发送前和接收后各调用一次 `ArenaData.ModifyDefensePos`，存 wire 坐标，回给原服务副本，仅在边界验证镜像一次。`x'=width+1-x`，Y 不变，索引拆成 `floor(pos/100),pos%100`。验证所有权、地图/格、扣除不再拥有的展示残留与最后一张卡的原编辑限制。首次无旧记录允许可编辑本地空防守形状，禁止将模板 NPC 卡写成玩家自有卡。好友 `formationType=1` 不被竞技接管。 |
| **1414→101414 GetOtherCardInfo** | 原敌卡详情确会对非玩家 `uin` 调用。按 `targetUin,cardUid` 同属被显示的本地 NPC。返回 `cardInfo,badgeInfos,allSealIds,sealBigAttrs,handBookGrowId,attrItemIds`，全部来自同一模板、NPC 快照与原计算，给该窗口所需的精确有效时装、等级、技能和属性。其他人物和错配 UID 为原路由或明确不可用。 |
| **10108→110108 ArenaGetTopRank；1113→101113 GetOtherDetailInfo** | 原 10108 绑定的线上式排行榜及荣誉继续待核对。为保留本地 NPC 详情，可在原排行窗的本地专用视图明确展示固定「本地 NPC 名单」，或在原候选格可见地提供同一头像动作。固定投影用原响应结构时只供本地名单渲染，隐藏名次和荣誉。冻结 ArenaRankWindow 头像只给 `ShowPlayerHead` 两参数，默认不可点。本地头像复用通用原 `RankingWindow` 的 `ActorService.GetOtherDetailInfoReq(targetUin)` 回调并打开 `PlayerWindow` 的只读外部人物分支。1113 回 `info:ActorMirrorInfo`、模板真实 `displayCards` 及原窗口必需的缺省值。个人线上式的注册、排名、公会或登录天数无实际来源时隐藏或显示本地类型。非本地人物、玩家本人及其它入口保留各自行为。 |
| **10103→110103 ArenaGetRecord。1905→101905 GetBattleRecord** | 10103 返回当前槽已成功计算的 `ArenaBattleRecord{opponent,isWin,battleUid,stamp,isDefend=false}`，初次无记录沿原提示。1905 按列表 `battleUid` 读出 `BattleRecord{battleUid,uin,targetId,sceneType,win,stamp,data,battleSeqId}`，其中 `targetId=NPC UIN`、`data` 是原 codec 的真实 `BattleCompleteData` bytes。原数据按钮/时间轴/回放共用这个记录，冷启后仍可点，删除/覆盖未获授权。列表从本地有效索引取，未知、坏数据和跨槽记录返回受控失败并释放 Waiter。没有原发起防守来袭就没有防守战报。 |
| **10114、10115、10116** | 原消费和领奖合同字段有据，执行条件不够。点击以可读的竞技缺证提示结束，原确认窗释放，无扣款、无领奖标记、无成功空包。显示原奖励配置时必须明确说明原规则，仅支持查看。周奖条目、赛季阶段、各档实际领取继续待核。 |
| **10104、10105、10107、10113、10118** | 当期客户端没有已查的竞技发起入口，按原契约表登记但无需用其来驱动新模拟流程。10113 只有已注释的消息定义。不得实现陌生重进 RPC、借这些接口绕过 1901/1503 或伪造支付。原支付、好友、公会和世界 BOSS 在本次边界之外。 |

原源码锚点均相对 `outputs/game-source-134405`。入口 `AdventureWindow.lua:119–122,405–447,574–577,636–641`、`ScheduleWindow.lua:695–714,757–790,884–895`、`CurrencyReturnWindow.lua:1204–1218`、`ArenaWindow.lua:8–28,58–69,222–282,315–435`。RPC `ArenaService.lua:15–35,38–85,88–189`、`FormationMgr.lua:16–72,125–132`、`FormationService.lua:9–36`、`FormationWindow.lua:3000–3050,3083–3098,5070–5079`、`BattleService.lua:23–66,99–115,210–217`。详情 `FormationCardTipsWindow.lua:34–69`、`ArenaRankWindow.lua:44–68`、`UIUtil.lua:484–553`、`RankingWindow.lua:73–89,471–485`、`ActorService.lua:169–176`、`PlayerWindow.lua:8–24,27–112,193–221`。战报与首播 `ArenaData.lua:39–59`、`ArenaRecordWindow.lua:21–116`、`BattleControl.lua:241–269`、`BattleUIWindow.lua:292–298,479–500`、`BattleFinishWindow.lua:148–159,393–405,489–496,675–713`。协议 `build/protocol-current.proto:538–559,848–1049,1174–1228,1231–1248,1293–1313,1338–1471,1494–1500,1883–1894,2152–2153,2291–2292,2312–2313,2391–2400,2631–2662,3913–3930,4128–4144,4153–4173,4375–4385,7899,7934,8145–8155`。

## 本地对手、槽位、榜与可见边界

- **身份与真源。** 配置 `BaseArenaLevel[50300101]` 是单条模板，四卡 10000101/10000134/10000104/10000118，右侧站位 1203/1305/1604/1702，地图 50301101→30601。它没有可证明的 NPC 成长或实体对应。原 `BaseArenaRobot` 50305001–50305041 的 246 个组 ID 没有冻结组阵实体。真实 10101 归档仅有三条匹配摘要，带真实人物的一律不进入本地阵容。可定义一个固定小池来填原三候选控件，以真实模板的不同约定实力作为本地替代，明确标「本地 NPC · 固定练习阵容」，在阵容/详情展示实际等级及模板。固定候选数量来自原窗口和协议，NPC 强度和名单安排属于明示替代设定。三个候选的内部次序只用于稳定选择，页面不以赛区名次呈现。使用 `BaseBurst[1001]` 的已验本地对练配置，与不能直接当爆裂 ID 的 `badge_id=21110800` 区分。原配置见 `BaseArenaLevel.lua:2–21`、`BaseArenaMap.lua:2–56`、`BaseBurst.lua:2`、`BaseArenaRobot.lua:2–14,522–534`、`BaseArenaTargetRule.lua:2–12,200–210`。
- **映射与快照。** 使用稳定本地 NPC ID 到 int64 UIN 的显式映射，再映各卡/建筑 UID。在当前槽检验玩家 UIN、玩家已有卡/物品 UID 与本地身份不会冲突。法定 `BattleUnitInit.uid` 用最终 Task 1 的策略，避开原网格 UID 小于 10000 与派生单位占用区，不用 double 化的 `tonumber` 链或小负号假 UID。若真实自有卡 UID 不满足原战斗实体边界，规则明确失败或经复审的逐战映射同时调整两侧、总攻引用、战报查找并记录映射版本。NPC 的 `ArenaMirrorInfo` 与 `ActorMirrorInfo` 用同一身份投影，`randNameId=0` 显示明确本地名称。不借原 `BaseName` 覆盖本地标签，也不填真实公会、在线时间。头像来自合法冻结 `BaseFashion`，1414、1113 的卡表与当前对手为同一版本。来源 `ArenaMgr.lua:26–38`、`BattleScene.lua:610–615,699–707`。
- **布阵和属性。** 30601 宽 17，原左右各 6×6。攻击以客户端左方坐标检查。防守 wire 在右，验证时镜像回玩家编辑半场。检查 `BaseMap.role_site` 与对应 `role_site_type` 职业位、`building_site`、不重复格/实体、`min(BaseArenaMap.role_num, BasePlayerLevelUp.arrange_num)`、已拥有建筑及 `BaseBuilding.cost` 合计不超过原 `BasePlayerLevelUp.cost_num`。队长 cardId 应在有效阵容且总攻条目引用的卡 UID 属正确职业、当前阵容内，去除回包的失效引用不默许无主卡。初始 50301101 地图与其它图、建筑的真实库存和 `historyHighRank` 条件分开。只允许已证地图与已有合法物品，不能拿本地榜位代替原真实解锁库存。真正玩家战斗复用 `OfflineBattle.lua:168–202,499–520`、`OfflineSeals.battle_fields` 实际印章 ID/大印章加成、真实 `activeHandBookGrowId/attrItemIds`、已读取的徽章组/加成和 `CardData.CalculatorCardAttr`。卡等级、突破、觉醒、时装技能和最大生命以当前装备冻结后的实测公式构建。原源码见 `FormationData.lua:47–113,122–144,175–179`、`FormationWindow.lua:1109–1117,1181–1198,1493–1520,1931–1932,4290–4324,4610–4627`、`CardData.lua:231,428,518–591`。
- **原排位规则和本地对练边界。** T(390) 明示胜过高位对手后交换双方名次，挑战低位无论胜负均不变。它未给出计次、何时提交名次或未成功开战如何处理。当前原排位与计次结算整体挂起。对练用固定的名单位置来定位 NPC，实际胜负只进入「本地对练战绩」，不写任何排名、最高位、勋章或领奖资格。T(390) 作为后续原排位补证时可复用的已证规则留存。来源 `ArenaRankWindow.lua:18–21`、`ArenaMgr.lua:1,16–24`、`BaseWord_cn.lua:745–748`。
- **计次消费整体暂挂。** `BaseFixed[70010107]=5` 只从原日程/购买文本证实显示最大数和单次购次补量，现有原档仅观察到一次 `fightNum=5,buyNum=0`。原竞技点击检查现有 `fightNum`，没在客户端减次数。原 `ArenaResetFightNumRsp` 以服务器返回字段更新缓存，缺购前后真包。当前 1901→1503 原成功回包没有 `fightNum`，原服务立即将其保存并进战斗。旧 `ArenaFightRsp` 声明有 `fightNum,nextFightTime`，冻结客户端没找到该请求发送点。原 `E_MSG_UPDATE_OPERATE_RECORD` 在 ArenaWindow 分支为空，冻结字节码 `HandleMessage` 中该比较直接落至 `return0`。原文本 T(375/432/434/440/871) 分别涉及数量标签、可买、次数不足、购买上限或补量确认，T(387/390) 只说明奖励或换位。以上无从推出胜负是否各扣 1、在哪一步扣、取消或服务器错误是否返还，也不能推出初始额度、重置和 CD。当前对练没有配额项，既不上报永久正数，也不赋予新的无限次数资格。来源 `BaseFixed.lua:103–116`、`BaseBuyTime.lua:98–125`、`ArenaWindow.lua:263–313,315–410,423–441`、`ArenaService.lua:38–46`、`BattleService.lua:54–66,107–111`、`ScheduleWindow.lua:772–780`、`BaseWord_cn.lua:700–703,733–748,857–879,1919–1922`、协议 954–965、1023–1038、1417–1438。
- **可见文字与发起动作。** 原旅程、日程和竞技大厅显式出现「本地 NPC 对练 · 不计场次、不参与排位」，显示原运营分支待核对。保留原对手、编队、对练确认、原战斗结果、时间轴、战报、回放和 NPC 资料。只在玩家当次明确确认时创建一笔对练任务，随该视图和会话失效。再次进场需重新选择和确认，不自动开启下一局，且不显示新建次数、额度恢复、无限次或买次数。原布局中的次数、CD、正式排位和奖励资格区，在本地对练只显示其待核对状态或隐藏。真实原奖励表可查看，其领取入口保持明确暂挂。原奖励/日程红点仅在本地模式跳过真实资格判断。来源 `RedDot_Arena.lua:3–16`、`ScheduleWindow.lua:769,884–895`。

## 备战、异步、幂等和恢复

1. **1901 合法备战。** 在当前槽 `profile.localArena` 私域读写。用稳定的全槽战斗序列分配规则，候选可复用现有 `profile.nextBattleSeqId` 的分配入口，但预留动作不经过 PVE cost、`battlePrepares`、掉落、档案同步或共享剧情计数。若新域独立分配则证明号码空间与各场景隔离。对同一原网络序号及同参数返回原首次备战快照。不同输入复用序号明确拒绝。保存 `preparedSeqId,slot,originSession,arenaViewId,matchVersion,rank,npcUin,formationVersion,initData,preparedInitIdentity,prepareReceipt`。准备与提交均核对玩家本次已确认的对练意图和上下文。备战只写预约和可复用攻击布阵。保存前验证可构造原响应。取消可使预约失效，零结算写。重启发现旧 session 悬空预约时禁止以新进程私域继续同场，既有 1905 记录仍可读。
2. **1503 在同步响应构建之前进队列。** 只把 `ChallengeStageReq && sceneType==5` 且持有本次已确认对练预约的数据送进本地求解队列。正式竞技入口和无预约的场景 5 请求仍明确暂挂。在 `localSend` 原序列及 `MsgWaiter` 已登记之后、`queueResponse/buildResponse` 之前转给竞技分支。当前固定版 `queueResponse:876–890` 明确先算 `buildResponse` 后才延迟派发，将 1503 塞进通用 handler 会卡住原 UI。主线程调度只绑一个当前私域 task，在下一有效更新启动，用已通过 APK 的单调时钟和逐帧预算驱动。初始化、配置/首帧、原始 codec 及存档写入分别实测耗时。帧回调必须在所有终态、切槽、退出或卸载时解绑，无全局联网重试替代。其它场景包括 1503 PVE 原样走既有 `buildResponse`。`maxSteps/maxSeconds` 是单次推进预算，到界即返回 pending 并在后续更新继续。只有原帧/总更新次数守卫或已校准整体 deadline 超限时明确失败。
3. **重试与过期。** 同槽、同 active session、同 `preparedSeqId`、同输入身份完整匹配才复用一个 pending job，原同序号重试只订阅一次。即便原 Net 的重试产生多网络序号，不能多计算或用多个成功派发让原 `BattleService.DealChallengeStageRsp` 重开应用窗口。选择一个仍有资格的等待序号发真实回包，其他退场序号按原 `MsgWaiter.ReceiveMsg` 独立清理。对练名单或对手版本变化时释放等待并要求用户重新选择，保留 5407/5408 与 `arenaForceRank=true` 的原正式竞技引用。消息变更、已离开或切槽只清自己的等待条目，不能隐藏其它请求的等待窗。原 `MsgWaiter` 同序号去重以及 5/3/3 秒重试必须与本地 task 共用正确身份，技术 deadline 需要原 APK 校准并在原重连分支前明确失败。`-1000` 组合已有独立短提示，未确认需要外部服务时不能冒充 5407/5408 等条件。用户结束已提交战斗的播放可跳到同一原结果，任何退出都不回滚已提交的结果。
4. **只交可信战果。** 对比请求与保存的 `sceneType,stageId,seqId,slot,session` 和 `battleData.initData` 的协议等价内容，允许 protobuf 规范默认字段差异，不能信任任意传入的 `win`、种子、属性或局部战果。Task 1 只拿冻结备战快照运行。终态检查 `result.win` 是布尔且与原输出一致，`teamState1/2.uin`、双方 UID/映射、`totalFrame`、`skillInfos/单位伤害/统计` 可消费， 1503 的 init 与 solver 返回 init 相符。通过原 native `pb.encode("BattleCompleteData")` 和 decode 验证双方 IDs、完整统计和真实二进制。再验证目标序列的 `ChallengeStageRsp`、`GetBattleRecordRsp` 及 `Msg` 可编码往返。先构造候选回包再写任何场次、榜位、战绩或回执。失败不发布只含少数碰巧有效字段的直播。
5. **提交及索引。** 持久幂等键基于 `realm=arena/slot/prepareSeqId`，保存原 `originSession` 和输入身份作重试鉴权。使用单次 `store.settle_once`，mutator 重读有效预约归属、当前名单版本/对手、明确对练意图与记录 ID 可用性，只提交真实战果索引及不可变回执引用。该事务没有次数账、榜位或其他经济写入。视图再次更新前读取已提交副本。提出稳定独立 `battleUid` 作为 int64 记录 ID，索引成对绑定 `battleSeqId`、玩家 UIN、NPC UIN 与版本。不把同一次模拟的网络 seq、结算 seq 和记录 UID 混用。该提交既不包住逐帧求解，也不把玩家全档私下替换为 job 创建时的旧副本。
6. **失败和重启。** 备战后或求解中崩溃，当前 session 不再有效，保留无结算的旧预约并在确定下次合法写时处理，对练战绩未提交。写入前报错不触碰以上字段。主档写中断沿现有 Profile 主备恢复。重读可用档中若找到匹配的完成回执则以已发生为准，回复丢失也只用已提交记录重构，若回退到提交前档则从未发生的状态开始下一次合法新预约。根不需要承诺原版额外的重进 RPC。冷启后原路径是读 10101/10103/1905。没有活动会话或窗口时不得为旧响应空开播放。SDK、支付或其它域不会被这套恢复接线调用。

固定版锚点 `patches/lua/OfflineBootstrap.lua:68–123,237–253,555–567,727–776,876–919,942–1021`，`OfflineBattle.lua:168–233,415–424,465–587,691–727`，`OfflineProfile.lua:138–238,269–315`。原 `MsgWaiter.lua:1–32,35–77,97–135`、`Net.lua:24–55,72–99,117–148`。

## 战报字节与 native 往返

**建议先做单份 ASCII 载荷。** Profile `storage_copy` 对 Lua string 原样传给 Json.encode，键编码只处理稀疏数字键。原 `Json.lua:225–239` 转义表覆盖的是常见字符，`OfflineJson.lua:51–69` 会拒绝未转义控制字节。再经 `CS.System.IO.File.WriteAllText`/ReadAllText，任意 protobuf bytes 的 NUL、控制字符和无效 UTF-8 无法保证无损往返。选易测的单一 ASCII 形式，例如严格偶数长度的 hex。若用 base64 须固定解码检查与可用原接口。每条 `BattleRecord` 保存元数据、`bytesEncoding,byteLength,schemaVersion,storedData`，并在已有可重用的校验机制可用时保存校验值。持久回执只保存索引/绑定和必要 wire 元数据。不同时持久存储整个纯表、编码与回执中的又一份大内容。原内存播报仍使用原 codec 解出来的纯表。外部查看该战报用 1905 前才从 ASCII 恢复真实原 `data` 字节，校验长度及 decode、场景、双方、UID 和记录索引。只读请求不走能量同步或存档重写。

**回放与体积。** `BattleCompleteData` 不能丢 `randomSeeds[]`、两侧 `unitList` 与成长快照、`buffs`、完整 `teamState1/2,unitDamage[],skillInfos[],unitRecords[],totalFrame`。原 `ArenaData.CacheBattleRecord` 通过 `Net.DecodePb("BattleCompleteData", record.data)` 存入以 record UID 索引的缓存。原 `BattleMgr.InitBattle(record.battleData,nil,true)` 回放，伤害、时间轴与结果取相同内容。不要以当前卡属性重建历史。若真实体积/卡顿使主档单份 ASCII 方案不可接受，再测有界二进制侧写，先验证写入完整和校验后才让 Profile 事务原子发布引用，保留主档和可恢复备份引用的文件，未提交副本永不被读取。本期先给确切峰值与响应时间，不制定未知原战绩保留期。现有 Profile 写入是 temp/backup/Copy 的可恢复策略，在测试中核实故障注入边界，不把它称作操作系统文件替换的原子 fsync。

相关 `OfflineProfile.lua:4–15,90–99,156–187,217–238,271–315`、`OfflineJson.lua:51–101,169–173`、`ArenaData.lua:49–59`、`ArenaRecordWindow.lua:50–116`、协议 1293–1313、1361–1377、3913–3930。 [既有战报合同](../../../outputs/codex-battle-record-contracts.md)

## 实施顺序和验收

- [ ] **先 RED。** 对当前固定基线创建聚焦失败用例，调用真 `OfflineProfile`、原 ArenaService→FormationService→BattleService→MsgWaiter/Net 及原窗口可运行分支。用既有 Task 1 的匿名真实胜/负基准构造 NPC，断言原 10112→1902→1901→自动 1503、原 1503 进入异步注册时未调用 solver.step、原第一帧只由有效调度推进。观察基线仅有 10101 snapshot、缺该路由或没有完整 battleData 的预期 RED，不能用缺本机依赖当预期失败。
- [ ] **先连只读与布阵。** 检验老归档 10101/日程既有样本和本地视图隔离，NPC 标签、固定名单和头像点击、1113/1414 的对手与卡一致、同一名录版本只用固定位置键。攻击槽 5 验证原 `1902` 的请求 rank 与无副作用，写回后原打开不丢卡位。防守类型 0 原UI保存/reopen，两次镜像往返无偏移，建筑预算/格与合法拥有权都实际断言。保护好友类型 1 和 PVE 槽 10000。
- [ ] **原求解链 GREEN。** 展开原 listener 真走 1503，一胜一负分别出真实战绩，次数、排名、背包和奖励字段不写。单批到预算可让出并继续，只有整体守卫或已校准 deadline 超限才无结果失败。对手版本变化、放弃、取消、跨槽及旧响应释放原等待器并无战绩写。重送同一 1503 seq、同备战不同网络 seq、回复丢失再重试均只一次 store commit 和一次原首播。模拟备战成功后进程关闭、求解中崩溃、codec 抛错、Profile 主写失败和已提交但未派发等阶段。重点测 native int64 大于 2^53 往返、坏 ASCII 记录失败、已提交的战报在换阵容或成长后仍读回同一字节。
- [ ] **聚焦与一次标准全量后交独立复审。** 草案建议执行者新增 `tests/test_offline_arena_lua.py` 与 `tests/lua/offline_arena_test.lua`，先跑该测试看到有意义的失败，再跑它和已有 `tests/test_offline_bootstrap_lua.py`、`tests/test_offline_profile_lua.py`、`tests/test_offline_profile_json.py`、`tests/test_offline_arena_solver_lua.py` 的受影响项。聚焦命令可用 `python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-chain-focused` 加上述实际文件或 case。真 native codec 与原窗口结果以单独设备证据为准，宿主替身覆盖范围需注明，且不把纯响应解码当实机流程。
- [ ] **Task 3 原 APK 验收由根安排。** 隔离研究槽正常启动，从原旅程明确选择「本地 NPC 对练」，实点对手并拖卡/队长/总攻。确认后等真实胜局和负局，检查原 1901/1503 调用顺序、净响应一次、帧数/双方伤害/总攻/时间轴、首播/跳过/结果。错对手提示后允许重选。NPC 1414 和 1113 真可点，防守返回/冷启恢复地图坐标。战绩页查看数据和时间轴，从实际记录回放，再冷启重复，比长度、载荷和 64 位 UID，回放不得开新结算。核实原计次/排位/购买与领奖入口有待核对说明，对练胜负前后无次数、排位和经济字段写入。场景 5 的玩家养成、合法建筑和长局，需对照原生统计、主线程体验、窗口退出取消和实际 codec 缺省。

本草案不把可读档、一次顺利播放或有限 NPC 研究场等同于全竞技或全游戏交付。尚待原运行证据的范围是机器人组实体与匹配补位、原排位结算、分区/赛季切换/日界、原 CD 规则、挑战次数初值/扣减/恢复、购买实际扣费/回包事件、原榜奖励/荣誉/地图或建筑授权/任务邮件、自动防守来袭、原回放保留周期与主动断线重入。它们留在既有原规则集中核对，不扩展为公会或世界 BOSS 施工。



## 最终检查与交付

- [ ] 聚焦覆盖实际新增测试、Bootstrap/Profile、原求解器及coverage；`python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-chain-focused`加核准实际文件。关键冻结原服务/窗口/字节码分支不能跳过后称全绿。
- [ ] 随后一次标准 `python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-chain-full`，准确记录通过数/跳过/时间；之后仅因新改动或具体失败再跑必要范围。
- [ ] 自审、diff --check、只显式提交任务文件与outputs/codex-arena-practice-chain-report.md，返回完整BASE/HEAD；不收根文档、其他研究或profiles，不git add .。
- [ ] 根独立复审通过后在原UI实点真实胜/负、攻防保存、NPC资料、数据/时间轴/回放和冷启、事务故障及错序；对练成功与原计次/排位/运营仍暂挂分别记录。完整竞技和全游戏完成条件均未在本子任务内假定达成。
