# 星落 134405 历史小游戏离线契约

首选第 2 期 **绮趣丰盈祭 · 丰盈仓廪**（活动 70060502，分期配置 70440002，游戏 70441002，展示编号 2）。原 Lua 在客户端建立物理场、生成作物、处理合成和计算积分。冻结配置给出积分权重、每日完成上限和奖励，中文界面另写明每日领奖条件。原玩法、一次有效结算、日奖和按完成次数发放的活动任务具备实施依据。本报告是静态契约核对，实机动作与成果仍需验收。 [活动映射](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseActivity.lua:1953>) [分期配置](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseActivityStageConfig.lua:184>) [小游戏配置](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseActivityStageGame.lua:34>) [原游戏名](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseWord_cn.lua:51277>)

## 三条共用 RPC

协议在多行的冻结导出中可逐字段验证。三个请求都以整数 activityId/gameId 路由。各游戏的 records.counts、playSec、extStat 和 subId 由各自原调用决定。丰盈仓廪省略 extStat 和 subId。三条请求均无 data 或 bytes 业务字段。 [请求与响应定义](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:174>) [消息号](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:2763>) [MiniGameRecord](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:4740>) [第 2 期原发包与监听](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameService.lua:1>)

| RPC | 丰盈仓廪链路 |
| --- | --- |
| 10810 → 110810 | 主窗取信息，回包由原 Service 更新小游戏缓存并刷新窗口。返回同一存档的 taskList、records、累计积分 miniScore、每日积分 miniDailyScore、每日领奖状态 miniDailyStat、最高分 miniHighScore、当日次数 miniDailyNum、extraCount、gameId。该期没有 extraCount 的已知业务键。读取保持幂等。 |
| 10811 → 110811 | 结算传 records={counts={}, point=原窗积分, stamp=0} 及原 playSec。成功回包的 protobuf 正文为空。落盘后才回成功，原监听器再发 10810，随后可从界面、记录和存档核对实际变化。 |
| 10812 → 110812 | 原按钮仅在 FINISHED 时发活动和游戏 ID。成功返回 gameId、DropTuple 格式的 rewards、REWARD 状态和 extraCount，原 Service 显示实际奖励并重读 10810。领取资格与发放在同一事务处理。 |

## 原对局与结算

- 主窗开始按钮打开原游戏窗。原窗根据 UI 区域配置场地，原控制器用 World.New 建立本地物理世界，在新局生成 1–5 级的待落作物和下一作物。玩家横移并放下作物，两个同级且低于 11 级的作物碰撞时合为高一级，原窗统计每个**合成产出等级**的次数。分值表按 1–11 级为 0、1、3、6、10、15、21、28、36、45、55，分数等于合成次数乘等级权重后求和。沿用原 Lua、UI、碰撞和随机序列。 [开局与原按钮](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameMainWindow.lua:67>) [场地与启动回调](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameWindow.lua:231>) [本地随机出果](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:140>) [原碰撞合成](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:267>) [原计分](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameWindow.lua:64>) [合成计数](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameWindow.lua:104>)
- 碰过场内物体的作物持续压在终止线超过 2 秒会触发结算。结算面板的结束和再来一次都先提交。结束回主窗，再来一次在成功回调中释放当前场并重开。局中退出先暂停，取消可续当前局，确认则用当前分数直接提交。原局面在 Lua 内存中，读取协议没有续局字段，冷启恢复已提交的成绩和权益，玩家可照常开新局。原窗口在开局、移位、落果和重开均无扣除体力、道具或货币的调用。 [终止线和计时](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:380>) [退出、取消与重开](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameWindow.lua:288>) [结算按钮](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameSubmitWindow.lua:32>)
- playSec 须沿用原路径。自然结束取 math.floor，退出确认取 math.ceil(controller.GetElapse())。反编译控制器仅在落果等待期间推进 miniGameElapse，下个果实生成后清零，故真实正常路径可送 0，字段不能当成整局用时或防重凭据。counts 为空，离线端若要核验 point 来源，可让原结算路径提交当前本地局的可信结果并绑定局标识。不能从空 map 重算、给通用 RPC 凭空补分，或按两个相同分数把两局合并。 [自然结算入参](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameSubmitWindow.lua:8>)

## 每日奖励、任务与证据边界

- **日奖门槛为当日一次。** 本次可实施的结算是原客户端自然终止并由原界面提交的正分局。该局计一次收获，即使原请求的 playSec 为 0。T(20523) 原文为“今日收获1次  %s/1”，按钮依据 miniDailyStat。配置 game_day_reward 为 1:21001002:100，物品 21001002 是该期活动代币丰收麦穗。T(20536) 对应“今日完成上限”，任务页显示 min(miniDailyNum, 2)/2，两套配置的 game_day_num 都是 2。game_day_score 与 game_score 均为 999999，不能用这些值替换一次收获的显示条件。 [日奖按钮](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameMainWindow.lua:6>) [今日收获原文](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseWord_cn.lua:10378>) [完成上限展示](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameTaskWindow.lua:88>) [代币归属](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseItem.lua:1439>)
- **活动任务另走 10804。** BaseTask 70460201–70460212 的条件为 267，参数是完成次数 1–12、活动 70060502、游戏 70441002，原文为“「%s」完成%d次”。每档奖励为 21010102 ×10 和 21001002 ×300，配置另有 open_condition={"70020100:1"}。任务窗发活动 ID 和真实 int64 taskUid，成功后读取 10810 刷新。稳定的本地 taskUid、累计完成量与各档领取状态应持久化，资格应沿实际条件解析。 [首档任务](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseTask.lua:16913>) [任务中文条件](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseWord_cn.lua:50893>) [任务按钮](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameTaskWindow.lua:19>) [10804 协议](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:223>)
- **尚待证的服务端边界。** 开始按钮可直接进局。第三局到达完成上限后，原端是否拒绝提交、只更新最高分与记录、还是允许其他形式的练习，无法从静态源码确定。零分或即时退出是否计作一次收获、历史记录保留上限、服务器任务 uid 分配和官方跨日边界也待证。第 2 期提交复用错误提示 20521，中文含义是“积分超过单局上限，本次采撷结算失败”。该提示未给出线上有效时长或最低分。暂挂这些边界的官方行为，不凭提示扩写规则。
- **原服日界待证，跨日分支暂挂。** 心跳提供通用的 nextRreshDaySec，客户端在 loginDays 增加时广播跨日事件。第 2 期副本窗收到后仅检查活动是否到期，小游戏主窗和任务窗从 10810 消费当日状态。协议另列 MRT_ACTIVITY_DAILY，当前源码及已有核查记录未建立它与第 2 期 10810 当日次数和日奖资格的对应关系。以原服配置或第 2 期在同一重置边界前后的回包为补证目标。 [原心跳字段](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:454>) [模块重置枚举](<<WORKSPACE>/starfall-offline/build/protocol-current.proto:3651>) [跨日广播条件](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/LoginData.lua:160>) [分期窗跨日处理](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2DungeonWindow.lua:259>)

## 本地历史入口与持久状态

原活动路径在汇总的 stageAct 按 BaseActivity.parameter 缓存阶段信息和配置，再由 ActivityDungeonMgr.OpenWindow(2) 选择 Activity2DungeonWindow，经 MiniGameBtn 进原主窗。原剧情回顾路径传 plotShowId，走单独的剧情分支。活动窗口会按 endStamp 处理过期，已审 a9e0258 基线的 GetActivityAllReq 则是快照/回退读取。首个小游戏可在明确标注“本地历史模式”的档案入口设置仅供该入口使用的活动上下文与 show_id，按原脚本加载 Activity2_MiniGame，然后直接打开 Activity2MiniGameMainWindow。缓存需要提供原 Service 实际消费的 70060502 与原 stage 配置，退出后还原之前的活动上下文。等分期副本等模块可用时接回原完整活动路径，不把历史场次拼进当前运营活动汇总。各期原 Service 监听相同响应号，同会话解锁第二期以外的游戏前，需核对活动上下文与回包归属，防止跨游戏刷新、串用缓存和重复奖窗。 [原活动缓存](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityDungeonData.lua:20>) [原主入口分派](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityDungeonMgr.lua:3>) [原第 2 期游戏按钮](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2DungeonWindow.lua:228>) [多监听器分发](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Net.lua:151>)

本地记录按存档、活动 ID、游戏 ID 隔离，区分局收据、总量、当日进度、日奖与每档任务领取。以同一离线时钟赋提交成功的记录 stamp，原记录窗用该值排序并显示相对时间。进度、资格位、库存与收据单次原子提交。局内重送用实际局标识或现有事务会话和请求序号识别，同一份当日领奖状态和稳定 taskUid 分别约束日奖与任务奖重复发放。校验失败或写入失败不产生成功状态。重开/重启只从已提交账本恢复。 [原记录消费](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameRecordWindow.lua:18>) [项目持久事务](<<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:271>)

## 第 1 期备选

第 1 期花田采撷同样有可复用的原完整对局。原控制器从本地空 3×3 场开始，按原计时生成三类花并随机选择空位，原局长 30 秒。玩家采到花后累加种类计数，原面板按权重 10、15、40 算分。10811 发 counts[花类型]=采到数量、point、stamp=0 及固定 playSec=180，提前确认退出也送 180。第 1 期分期表的 game_day_num=999999，而独立小游戏表是 2。game_day_score=2000 出现在今日积分上限展示，日奖按钮描述是参与一次。优先核对第 2 期，花田采撷的结算次数与每日积分如何共同参与结算待证。 [采花控制器](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity1_MiniGameController.lua:124>) [采花计分提交](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/ActivityMiniGameSubmitWindow.lua:44>) [两表次数差异的分期行](<<WORKSPACE>/starfall-offline/outputs/game-source-134405/BaseActivityStageConfig.lua:84>)

## 最小可验收流程

1. 用隔离存档断网启动，进入标注的第 2 期原小游戏主窗。原 10810 显示未完成和空历史，开始后在原场景实际移动、放置和合成作物。记录真实合成事件和等级分值，以原屏幕积分核对提交 point，核对开始及操作前后库存无扣费。
2. 至少完成一局正分自然终止及一次取消退出后继续操作。通过自然结算按钮提交，观测原 10811 成功后的 10810 刷新和原记录页，核对正分自然结束局恰好新增一条记录和一次完成，正确刷新最高分、首档任务与日奖。观测原请求 playSec 为 0 时仍正常结算。另走结算后再来一次，确认新场清空且保留上一局成绩。
3. 用原按钮领取日奖及已达成的首档任务。各自比对实际到账数量、领奖状态与显示。以同一原事务重送、换请求序号重复领取、存档写入失败三种方式验证无额外完成次数、无双发、无进度和库存分离。
4. 冷启从原窗口核对同一当日状态下的记录、最高分、累计任务、已领权益与包中物品。原服日界、第三局、零分和即时退出留待集中核对，跨日分支在取得对应证据后单独验收。其余历史游戏维持各自证据状态。
