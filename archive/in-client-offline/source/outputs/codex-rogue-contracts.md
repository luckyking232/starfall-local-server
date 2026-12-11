# 肉鸽客户端契约与实施验收

核查对象为冻结版 `outputs/game-source-134405`，源码引文均相对此目录，`patches/lua` 引文相对项目根目录。协议字段取 `Proto.lua:2` 的 protobuf Schema，消息编号另有独立物理行。本文记下客户端可证实的行为和离线工程必须满足的条件。此次只做静态核查，未运行 APK、未读私有账号存档，未取得原服务肉鸽实包。

## 单局和界面状态

1. 肉鸽封面读 `GetRogueInfo`，还会读周任务、动态和图鉴新标。开始或继续先请求 `GetRogueStateInfo`。若 `themeInfo.running=false`，以所选 `difficultyLevel` 开局，再查封面信息并打开初始选择。初始选择先宝物再招募，宝物数量取 `initialTreasureCount`，招募需恰为 `initialRecruitCount`。断点按局内 `treasureIds`、`cardInfos` 是否已产生回到宝物页、招募页或地图。关窗口本身可退出界面，保留单局。证据 `RogueWindow.lua:62–105`、`RogueGameMgr.lua:358–384`、`RogueGameStartChoiceWindow.lua:87–149`。
2. 地图图形和连线从 `BaseRogueChapter`、`BaseRogueNode.pre/next` 读取。当前节点未 finished 时只能重开当前节点，已 jobDone 且还有奖励时优先开领奖。完成后只允许下一列且是当前节点子节点。无当前节点时按已处理节点最大图层的下一层进入。不要把图内列序号当成章层 `chapterInfo.layerIndex`，也不要在章首凭空构造 `curNode={}`，原窗口会访问真节点的坐标。证据 `RogueGameMgr.lua:3–50,195–287,322–331`、`RogueGameMapWindow.lua:350–393`。
3. `EnterRogueNode` 返回当前完整节点。类型 1/2/3 进入普通/遭遇/BOSS 编队，11 商店，12 剧情，13 补给。战斗赢后按真实结果更新单局和卡牌，待领取时保持 `jobDone=true, finished=false` 并保存 `rewardOptions/doneRewardOptions`。离开确认通过 `ExitRogueNode`，允许放弃未领选项的界面流程，领取资格仍由节点状态和规则约束。商店与奖励窗都是两次确认退出。证据 `RogueGameConst.lua:1–31`、`RogueGameMgr.lua:116–191,579–603`、`RogueGameRewardsWindow.lua:144–225`、`RogueGameShopWindow.lua:145–154`。
4. 末节点退出后，同一章以完成节点记录推进。跨章回新 `chapterInfo`，换章动画按 `chapterId` 改变触发。终止可由 `ExitRogueNodeRsp.settleInfo`、`RogueNodeBattleResult.gameSettle=true` 或 `QuitRogueGameRsp.settleInfo` 进入。结算窗口读取旧局记录和新的主题进度。结算时主题响应缺少 `cardIds` 会被原客户端直接跳过结算窗，适合核验未完成招募的主动退出，也意味着已招募的结束响应须保留该局卡 ID 快照。封面和局内有两个退出响应监听，分别更新封面与局内窗口。证据 `RogueGameService.lua:100–118`、`RogueService.lua:112–119`、`RogueGameMgr.lua:310–320,579–602`、`RogueGameSettlementWindow.lua:65–95,217–299,345–346`。
5. 实战失败、实战手动退出和封面主动放弃是三条不同入口。原内核把真实胜负放在 `win`，手动离场设置 `abort=true`，封面调用无参 `QuitRogueGameReq`。客户端协议还允许战后仅更新节点及卡牌，或直接终局。败后能否继续、保留多少 HP、事件战失败分支的权威规则需实包或明确版本证据验证。证据 `BattleControl.lua:470–476,550–562`、`BattleFinishFailWindow.lua:17–26`、`RogueGiveUpWindow.lua:23–37`、`BattleService.lua:176–185`。

## 请求、响应与消费点

表中消息省略统一的 `Req`、`Rsp` 后缀。肉鸽 2201–2224 的响应编号为请求编号加 100000，见 `Proto.lua:393–440`。无参用 ∅。以下 repeated 数组用 []、map 用 `k→v`，未标类型的玩家可选配置编号为 int32。`ItemTuple` 有 `tupleType,itemId,count,uid`，`DropTuple` 有 `item,changeItem[],isNew`。

| RPC | 请求字段 | 响应字段与消费 |
|---|---|---|
| 2201 GetRogueInfo | ∅ | `themeInfo,trendInfos[],themeUnlockLevel,initialRecruitCount,initialTreasureCount,allCards[],cardBadges[]`。封面缓存、红点、两种开局选取数量和候选卡。见 `RogueService.lua:19–26`、`RogueGameData.lua:44–60`。 |
| 2202 StartRogueGame | `difficultyLevel` | `themeInfo,chapterInfo,rewards[]:ItemTuple`。监听读取 `msg.cardInfos`，但该消息的 schema 没有此字段。真正卡数据由 2203/2220 提供，别把未定义字段当成传输通道。见 `RogueGameService.lua:5–13`。 |
| 2203 GetRogueStateInfo | ∅ | `themeInfo,chapterInfo,cardInfos[]`。重开加载三份快照，非运行时仍须提供合法主题以便读 running。见 `RogueGameService.lua:33–41`。 |
| 2204 EnterRogueNode | `nodeId` | `chapterInfo,rewards[]:ItemTuple`。原回调从 chapterInfo 取当前节点以分发窗口。见 `RogueGameService.lua:42–47`、`RogueGameMgr.lua:224–244`。 |
| 2205 ExitRogueNode | `nodeId` | `chapterInfo,rewards[]:ItemTuple,settleInfo,extraGainTreasureId`。有非空 settleInfo 则直接结算，否则处理物品提示及章切换。见 `RogueGameService.lua:100–113`。 |
| 2206 EnhanceRogueCardAttrib | `cardId,attribId` | `cardInfo,themeInfo`。更新局内单卡及强化剩余次数/价格。见 `RogueGameService.lua:48–54`。 |
| 2207 ActivateRogueTalent | `talendId` | `themeInfo`。线上字段拼写确为 talendId，刷新主题天赋。见 `RogueService.lua:29–36`。 |
| 2208 BuyRogueNodeShopTreasure | `itemId`，实为宝物 ID | `themeInfo,chapterInfo,rewards[]:ItemTuple,gainTreasureId,unlockHolyIds[]`。展示购买效果并重刷当前商店。见 `RogueGameService.lua:55–63`、`RogueGameShopPurchaseWindow.lua:149–157`。 |
| 2209 RefreshRogueNodeShop | ∅ | `chapterInfo`，其中 curNode 包含新库存、价格和已刷新次数。见 `RogueGameService.lua:64–71`。 |
| 2210 FetchRogueNodeReward | `rewardId,param:string` | `themeInfo,chapterInfo,cardInfos[],rewards[]:ItemTuple,gainTreasureId,unlockHolyIds[],rewardId`。招募/复活请求传十进制 cardId 字符串，schema 注释还允许复活列表用竖线拼接，当前原窗口只传单张。重复领取错误码 2209 会触发全量状态刷新。见 `RogueGameService.lua:72–99`、`RogueGameMgr.lua:333–357`。 |
| 2211 QuitRogueGame | ∅ | `settleInfo`。封面及局内结束监听均用。见 `RogueService.lua:112–119`、`RogueGameService.lua:114–119`。 |
| 2212 GetRoguePicNewState | ∅ | `newTreasureIds[],newEventIds[],newEndingIds[],newHolyIds[]`。刷新对应红点集合。见 `RogueService.lua:94–102`、`RogueData.lua:101–117`。 |
| 2213 ClearRoguePicNewState | `roguePicType` | schema 空响应。应清该类 new 标记且保留已收录记录。类型 1 宝物、2 事件、3 结局、4 圣物。见 `RogueMgr.lua:40–45`、`RogueData.lua:80–124`、`Proto.lua:2734–2740`。 |
| 2214 GetRogueAllPic | `roguePicType` | `picInfo={uin,themeId,picType,picId2States:id→bool}`。键存在即收录，值判断 new。见 `RogueService.lua:84–92`、`RogueGameMgr.lua:709–713`。 |
| 2215 GetRogueTrends | ∅ | `trendInfos[],groupId`。动态条与红点。见 `RogueService.lua:74–82`、`RogueWindow.lua:98–104`。 |
| 2216 FetchRogueThemeLevelReward | `rewardLevel` | `themeInfo,rewards[]:ItemTuple`。刷新已领等级和道具弹窗。见 `RogueService.lua:39–49`。 |
| 2217 GetRogueTopScoreRecord | ∅ | `record:RogueRecord`。封面仅当 best > 0 提供记录操作，记录页读取本玩家时间、成绩、成员及收藏。见 `RogueWindow.lua:94–95,125–137`、`RogueScoreDetailsWindow.lua:19–125`。 |
| 2218 FetchRogueTrendTaskReward | `trendId,taskId` | `trendInfo,rewards[]:DropTuple`。缓存替换单条动态与展示掉落。见 `RogueService.lua:61–72`。 |
| 2219 FinishRogueEventStory | `eventId` | schema 空响应。服务端动作必须把剧情结束写入当前节点；原回调把内存 jobDone 置真，再开领奖或自动发 Exit。见 `RogueGameService.lua:120–127`、`RogueGameMgr.lua:142–163`。 |
| 2220 RecruitRogueInitialCard | `cardIds[]` | `themeInfo,chapterInfo,cardInfos[]`，替换全量肉鸽卡并打开地图。见 `RogueGameService.lua:14–22`、`RogueGameStartChoiceWindow.lua:136–143`。 |
| 2221 ChooseRogueInitialTreasure | `treasureIds[]` | `themeInfo,rewards[]:ItemTuple`。客户端临时把 `themeInfo.treasureIds` 作为获得宝物列表用于提示。见 `RogueGameService.lua:23–32`。 |
| 2222 FinishRogueEventKeyStory | `eventId,storyId` | `themeInfo,chapterInfo,cardInfos[],rewards[]:ItemTuple,gainTreasureId,unlockHolyIds[]`。刷新事件窗和卡，事件窗立即读取 `curNode.eventRandTreasure`，需要当前快照。见 `RogueGameService.lua:123–145`、`RogueGameEventWindow.lua:172–192`。 |
| 2223 ChooseRogueEventBattleStory | `eventId,storyId,preStoryId` | `chapterInfo`，保存事件战选择后才开原编队。见 `RogueGameService.lua:146–157`、`RogueGameEventWindow.lua:156–171`。 |
| 2224 SweepRogue | `themeId` | `themeInfo,gainTalent,gainExp`。原扫荡结果窗，封面上限读 `BaseFixed[70011301]=2`。见 `RogueService.lua:147–154`、`RogueWindow.lua:156–171`、`BaseFixed.lua:260`。 |
| 15001 GetCycleTaskInfo | ∅ | `taskList[],weeklyRewards[],refreshStamp:int64`。周任务状态、领取阶段和刷新时间。见 `RogueService.lua:122–132`、`Proto.lua:729–730`。 |
| 15002 CycleTaskReward | `rewardType,rewardId` | `goods[]:DropTuple,weeklyRewards[]`。类型 0 按 `BaseTask`，类型 4 按 `BaseTaskTarget.type=4`。见 `RogueService.lua:134–145`、`RogueLetterRewardWindow.lua:45–71,112–152`、`RogueMgr.lua:113–124`、`Proto.lua:731–732`。 |

`RogueCardUpdateNotify` 是编号 417 的单卡合并通知，`cardInfos[]`，当调用流程已有相同更新的响应时，不需要用空通知占位。协议错误码见 `Proto.lua:3095–3115`，包括无局 2214、锁难度 2201、前节点未完成 2205、当前节点未完成 2206、重复领奖 2209、已招同卡 2210、宝物已持有 2211、商店无商品 2212、刷新已上限 2213、初始招募已经完成 2216。当前离线 Bootstrap 的普通 Lua 异常只会返回 -1，因此若要原错误回调生效，需保留受控的协议错误出口。源 `Proto.lua:99`、`RogueGameService.lua:78–83,158–181`、`patches/lua/OfflineBootstrap.lua:645–705`。

### 持久化消息形状

- `RogueTheme` 有 `uin,themeId,topScore,level,rewardedLevel,exp,talentIds[],unlockedDifficultyLevel,curDifficultyLevel,treasureIds[],holyIds[],cardIds[],initTreasureIds[],running,onceEffTreasures[],freeEnhanceCardTimes,chapterId,starAttribPointAddCosts[],onceTreasureEffBattles:treasureId→剩余战斗数,startTime,keyStoryIds[],totalTalent,levelupStamp,sweepCount,allSealIds[],sealBigAttrs[],handBookGrowId,attrItemIds[]`。长期和局内字段共用结构；落盘仍分开，结束时返回主题快照。
- `RogueChapter` 有 `uin,themeId,layerIndex,chapterId,finishedNodeIds[],curNode,usedPoolIds[],stats:ROGUE_STAT→数值,nextNode2StageIds:nodeId→stageId,nextNode2PoolId:nodeId→poolId,lastNodeEndingId,triggerHideLayer,finishLayer`。
- `RogueNode` 有 `nodeId,stageId,shopTreasure2Prices:宝物ID→价格,shopResetCount,eventId,jobDone,extraReward,rewardOptions[],doneRewardOptions[],extraBuffIds[],finished,tokenAddPercent,attribPointAddPercent,eventStoryId,supplyRewardCount,eventRandTreasure,keyStoryId`。repeated 和 map 必须保留数组、数字键语义。数字字段如 `shopResetCount,eventStoryId,eventRandTreasure,tokenAddPercent,attribPointAddPercent` 在窗口参与比较或算术，需保证原解码默认值可用。
- `RogueCardInfo` 有 `uin,themeId,cardId,info:CardInfo,attribLevels:属性ID→等级,rogueAttributes[]`。recruit 包装卡与普通账号卡分离。保留 `CardInfo` 的 cardUid、cardId、等级、突破、觉醒、时装、技能和需要的属性键；图鉴/徽章来源用 `allCards[]` 及 `cardBadges[]:{cardId,badges[]}` 表达。
- `RogueSettleInfo` 有 `themeInfo,record,rewards[]:ItemTuple,gainThemeExp,endingId`。记录有 `uin,themeId,level,difficultyLevel,layerIndex,chapterId,lastNodeId,score,cardInfos[],treasureIds[],holyIds[],startTime,endTime,stats,allPass,endingId,totalTreasurePic`。结算页按配置寻找有效章、难度、主题等级和结局，分数直接使用 record.score。之后再启动新局，历史最高纪录独立于当前局。证据 `Proto.lua:2`、`RogueGameData.lua:14–63`、`RogueGameSettlementWindow.lua:65–95,217–325`。

## 已确认的配置、消耗和随机性边界

| 域 | 原数据和可检验规则 |
|---|---|
| 主题 / 起手 | 当前主题 50800001、组 101。经验道具 21160001、天赋点 21160002、局内币 21160003、属性点 21160004，天赋上限字段 `talent_max=74`。配置 `gambit_card=4`、`gambit_treasure="3\|50806100"`，起手池表的 50806100 有 13 个有效候选，条目第二值均 1、第三值均 0。推断可用 4 卡及该宝物池接线；3 是候选抽取数还是选择数、其他天赋的加成及候选卡组成，仅以响应计数/真实样本确认。见 `BaseRogueTheme.lua:2–37`、`BaseRogueTreasureDrop.lua:2–19`、`RogueGameData.lua:44–60`。 |
| 难度 | 组 101 的级 0–9 对应 50803100–50803109，选择窗允许至 `unlockedDifficultyLevel+1`，级 0/1 配置有 unlock。配置级 0 有 46603001/2/3、分数比 5000，级 1 分数比 10000，级 2 为 12000 并带 46603021/2。原 `CardData` 计算难度怪物倍率，高层 BOSS 及遭遇根据配置额外处理，避免预重复加成。见 `BaseRogueDifficulty.lua:2–62,266–305`、`RogueDifficultyChoiceWindow.lua:24–58`、`CardData.lua:319–361`。 |
| 路线 / 池 | 13 张章地图分为 3/3/3/2/1/1 共六层，151 个节点，102 个战斗/事件池（21 普通、9 遭遇、5 BOSS、67 事件）。过滤依据是 `group_id,type,difficulty_range,layerIndex_range` 及候选所带 `ending_condition` 字段。原图的 50831111 首节点 50911101，后继 50911102 与 50911103；本章末端商店为 50911108。首层真实关卡例子 51010101→51100111，事件池例子 51011201→50805101。运行中抽取结果须在重进和重启后保持；候选权重、跨章无放回范围、条件解释和回退策略待确认。见 `BaseRogueChapter.lua:2–132`、`BaseRogueNode.lua:2–52,130–149`、`BaseRoguePool.lua:2–25,170–288,457–466,549–554,669–675`。 |
| 基本奖励 | 50911101 的普通选项 50841011:10000、50841111:10000、50841202:5000，附加项 50841205。对应 20 局内币、3 属性点、50806102 宝物池、50806105 宝物池。客户端按 `floor(基础数量 × (1+节点奖励加成/10000))` 显示币与属性点数量。5000 的概率基数、抽取时点与额外奖励触发需服务证据。见 `BaseRogueNode.lua:2–19`、`BaseRogueNodeReward.lua:56–66,320–330,584–626`、`RogueGameRewardsWindow.lua:56–63`。 |
| 补给 | 50912111 的 parameter=3 和五项可选奖励，包含招募、币、属性点、治疗和复活。补给窗用 `supplyRewardCount` 限制已领取次数，其余节点不采用该专门上限。治疗例 50841005 的配置 2500 即界面 25%，复活例 50841006 的阶梯 2/2/2/3/4，从属性点余额验证。治疗的作用范围、复活 HP 与方式必须从证据补齐。见 `BaseRogueNode.lua:618–640`、`BaseRogueNodeReward.lua:35–54`、`RogueGameRewardsWindow.lua:13–22,41–85,95–105`、`RogueGameCardUpWindow.lua:213–241`。 |
| 商店 | 50911108 参数 `6\|50806101\|3\|50`，原 UI 明确读取第 3/4 段为最多刷新 3 次、每次 50 局内币。前两段推断为数量 6 和掉落/商品池 50806101，候选条目为 `treasureId:第二值:价格`，该池如 50811001:83:30；最终售价用响应 `shopTreasure2Prices`，购买后当前 SKU 从可售库存消失。抽取、重复过滤、折扣或补货逻辑需实包验证。见 `BaseRogueNode.lua:130–149`、`BaseRogueTreasureDrop.lua:19–30`、`RogueGameShopWindow.lua:44–86`、`RogueGameShopPurchaseWindow.lua:140–158`。 |
| 强化 / 圣物 / 宝物 | 属性是 40000103 攻、40000104 防、40000102 最大 HP，当前 HP 为 40000101。强化按组、属性、星级、**当前等级**查 `BaseRogueCardAttribEnhance.cost`，最终价为 floor(基础费用+按星级的偏移)，先可用免费强化次数，最高 5；效果对应升级后等级记录符。例一星攻击 0→1 基础 3 属性点且一级累计配置 500。原 `rogueAttributes` 字符串格式 `attrId:固定加成:万分比加成`。`BaseRogueHoly.unlock_condition` 1 类使用宝物类型、级别和数量，2 类固定 ID，例 50821001 含多个条件且有动态门槛 50802043。单条件提示仅说明可能触发，不等于已经达成。宝物 164 个，`BaseRogueTreasure.function_type/function_parameter` 及 `buff_list` 同时存在；战斗可确认类型 13 的额外 buff，但非战斗效果逐类需要证据，不能全部当展示用。见 `BaseAttribute.lua:2–39`、`RogueGameMgr.lua:396–405,635–655,675–695`、`RogueGameCardUpWindow.lua:94–114,155–194`、`BaseRogueCardAttribEnhance.lua:2–37`、`BaseRogueHoly.lua:2–27`、`RogueGameBackpackWindow.lua:256–273`、`BattleData.lua:234–269`。 |
| 结局 / 分数 | `BaseRogueEndingPool` 组 101 的 5130101–104 关联 51100321、51100322、结局 50806101–103，另有隐藏章标记。条件含 101/102/103（涉及关键剧情和已开结局），有 priority；组 102 数据不混入当前主题。记录统计有 16 项，例如难度系数和层数得分序列在配置，但结算窗直接显示服务给出的 score 和 gainThemeExp。`BaseRogueTheme` 的 score_exp=1240、score_talent=3 不能单独证明换算算法、舍入、上限和跳过结算条件。见 `BaseRogueEndingPool.lua:2–48`、`BaseRogueScore.lua:2–171`、`Proto.lua:2588–2606`、`RogueGameSettlementWindow.lua:217–245,302–325`。 |
| 长期进度 | `BaseRogueTalent` 用前置和道具费用，例 50804101 花 1 天赋点，增加 10 攻击，有下一天赋 50804104；特殊天赋另带 function 字段。`BaseRogueLevel` 用 `themeId×1000+level`，首两档 next_exp 均 100，首档奖 21000003×10000、第二档 21010001×5000；奖只发一次。动态用 `BaseRogueTrends/TrendsChapter`、`BaseTask`，周积分道具来自 `BaseFixed[70010039]=21000020`。服务端开放日、频率重置条件、周任务组和扫荡收益仅从客户端不能保证。见 `BaseRogueTalent.lua:2–21,154–155,312,469–470,617`、`BaseRogueLevel.lua:2–24`、`RogueScoreRewardWindow.lua:26–44,139–176`、`RogueLetterRewardWindow.lua:45–71,112–152`、`BaseFixed.lua:74,260`。 |

### 事件分支

`BaseRogueEvent.story_id` 指向 `BaseStorySimple`，原剧情读取器根据 `next` 和 `option_next` 走可见分支。在 `key_tag=1` 或代价条件触发时先调用 2222，再展示变更。条件 101 检查任一角色 HP 比例，102 检查所有，阈值为 abs(value/10000)；103 检查物品余额组合。保留 `eventStoryId,keyStoryId,eventRandTreasure` 及个人主题累计 `keyStoryIds`，服务端需验证故事可达，重复请求不二次扣费和发奖。先用事件 50805101 回归，140000101 到选择 140000191，路径 140000102 是至少一人能支付 30% HP 的可见条件并配置 40 币，140000103 配置 20 币代价及 50806111 池特殊奖励，140000104 为无奖励分支。精确 HP 扣至何值、所扣角色选择及特殊奖励规则待独立验证。对 type 5 战斗，使用对应故事 `stage_id`，先 2223 再原编队；该客户端事件调用没有提供 `params.extData`，使用已持久化的事件上下文校验，避免把探索玩法在 PrepareBattle 的 extData 注释套到肉鸽。源 `RogueGameEventWindow.lua:7–53,115–122,123–197`、`RogueGameStoryUtils.lua:150–195,322–353`、`BaseRogueEvent.lua:2–17`、`BaseStorySimple.lua:103887–103948`。

## 战斗端到端契约

1. 场景 **9**。先 `GetStagePrepareInfoReq` 携 `sceneType,stageId,extData,prepareStoreSceneType,quickBattle,simulate` 等场景通用字段，回 `info:StagePrepareInfo{uin,uid,sceneType,stageId,cardUid2Pos,buildUid2Pos,specialArray,leaderCardId,burstOrderSetting}`，另可带 `teamState1/2,extData,quickBattle`。保持场景/关卡等同编队请求。原编队从 `RogueGameData.GetBattleCardInfoList` 取包装中的 CardInfo、按 HP 检查可布阵角色。队长和站位等均验证属于当前局，不沿用账号通用编队。来源 `Proto.lua:2,2644`、`FormationMgr.lua:16–70`、`FormationService.lua:9–23`、`FormationData.lua:17–31`、`FormationWindow.lua:2285–2293,3000–3041`。
2. `PrepareBattleReq` 主要字段 `sceneType,stageId,cardUid2Pos,buildUid2Pos,extData,leaderCardId,prepareStoreSceneType,burstOrderSetting,quickBattle,simulate`。在当前节点（或选好的事件战步骤）上校验此次 stage 与阵容，分配 seqId。响应 `initData,initMd5`。初始化包含 `seqId,sceneType,stageId,randomSeeds[],actorLeft,actorRight,neutral,enemyUin,mapId,powerDifference,buffList,extData,specialBattleIndex,limitFrame,quickBattle,rogueData,buffs[],simulate`。实战 `quickBattle=false`，双方单位、地图、波次、怪群走原表。例如 51100111 的 map 10603、group 51200111，六个怪物配置及位置已存在。原 `BattleData` 消费 actorRight.monsterGroupId 构造怪物，避免与已展开单位重复。玩家 `BattleUnitInit` 发送 `uid,uin,id,pos,level,quality,grade,fashionId,hp,maxHp,skillLevels[],badgeSuitIds[],badgeAttributes[],rogueAttributes[],allSealIds[],sealBigAttrs[],handBookGrowId,attrItemIds[]`，用局内当前 HP/上限，原 BattleUnit 会在新战斗最大 HP 有变化时按比例调整当前 HP。源 `Proto.lua:2`、`BaseStage.lua:43239–43255`、`BaseMonsterGroup.lua:51345–51362`、`BattleData.lua:85–108,437–490`、`BattleUnit.lua:850–925`。
3. `RogueBattleData` 的字段为 `difficultyId,rogueTreasureIds[],rogueHolyIds[],rogueTalentIds[],aliveCardCounts[]:IntPair,tokenCount,consumeAttribPoint,buffIds[],chapterId`。difficultyId 是 508031xx 行 ID，和封面 difficultyLevel 分开。aliveCardCounts 的 key 是职业、value 是活卡数；资源数量及强化历史用于原 buff。原内核已从 difficulty、treasure、holy 加 buff，按 CardData 应用天赋和局内强化；一次性和阶段性效果由真实持久化状态派生，避免把同一 buff 同时手工添加和 config 添加。源 `BattleData.lua:217–273,721–735`、`CardData.lua:319–408`、`BattleBuffEffect.lua:499–526,668–679`。
4. `ChallengeStageReq` 由原战斗产生 `seqId,stageId,sceneType,win,battleData,abort,costTime,clientVersion,initMd5`。核心结算 `battleData.initData,totalFrame,killMobCount,unitDamage[],unitRecords[],teamState1,teamState2,skillInfos[],manuallySkillDamage[]`。两队的 `cardStates[]` 单项有 `uid,id,position,hp,maxHp`。从左方与已保存的已部署名单匹配写回 HP，避免复活未部署、改账号原卡或误取敌方。用 win/abort/真实战斗数据分支，未准备、序号错配、过期节点、同一序号不同内容不得推进。原控制器会带召唤过滤，但应只消费匹配的局内基卡。源 `BattleControl.lua:340–355,446–477,550–556`。
5. `ChallengeStageRsp` 含 `stageId,sceneType,win,info,currentChapter,FirstItemDrops[],itemDrops[],battleData,level,exp,firstPass,nextInitData,extData:bytes,activityDrops[]`。**extData 必须是 protobuf 编好的 RogueNodeBattleResult 字节**，字段为 `gameSettle,settleInfo,chapterInfo,cardInfos[],rewards[]:ItemTuple`。客户端收到后刷新封面、解码、写局内章和卡，随后回地图打开待领，或终局关闭战斗。原模块调用 `Net.DecodePb`，传 Lua 表、空字节或缺结果会丢状态或进入错误分支。事务回执应存结构化结果并在发包边界重新编码，或用可逆的文本方式包装字节，在发包时解包。现有存档 JSON 通过 C# 文本 I/O，且原 Json 编码器只转义少量指定字符，直接持久化随机 protobuf 字节没有往返保证。源 `Proto.lua:2`、`BattleService.lua:151–186`、`Net.lua:113–120`、`RogueGameMgr.lua:587–603`、`Json.lua:225–240`、`patches/lua/OfflineProfile.lua:84–89,139–149,202–213`。

## 分步实施与可单独验收

| 实施单元 | 具体回归 |
|---|---|
| 1. 状态和事务接线 | 在每档的 `OfflineProfile` 独立命名域保存长期主题、当前局、局内卡与币、选择/领取/事件记录、候选种子或已抽结果、结算记录。UI 所需当前币和属性点在事务内同步现有物品层，由 Bootstrap 现有 revision 推送。请求去重复用 session+sequence，另外用 runId、节点和奖励/剧情步骤验证跨重启的实际业务重复请求，战斗以持久 seqId 返回原首次响应。单事务写状态、物品和回执，不嵌套。验证旧档缺域可打开、双档隔离、非法输入不写盘、写盘失败回滚、重启不回退。参考 `patches/lua/OfflineProfile.lua:247–291`、`patches/lua/OfflineBootstrap.lua:116–125,165–177,565–588,645–710`。 |
| 2. 封面、开局和恢复 | 用真实主题和难度，按候选及选取数校验，建立局内卡深拷贝。分别在开局前、选宝后、招募后冷启动验证封面/宝物/招募/地图恢复；未授权候选、重复卡、越级难度应按协议拒绝。已有局时不会生成第二局。 |
| 3. 真实地图和奖励 | 索引地图、节点池和奖励，验证 50831111 下选 50911101 后只能进 02/03，选择一支后另一支不可再入。领取 50841011 或 50841111 后检查窗口/余额/回执一致；拒绝重复领和跨节点领。选补给节点 50912111 验证 3 次阈值，未选项不会入账。退出章尾展示真实下一章图，并对隐藏章有效配置另设用例。 |
| 4. 商店、强化与收藏 | 用 50911108 检查刷新 50 币、最多 3 次、余额不足及次数耗尽不改变库存，购买以当次响应价格扣费，刷新后已买宝物保持已持有。测试强化基础费用+星级偏移及免费次数、满级拒绝，原 UI 数值变化。宝物、事件、结局和圣物图鉴新标清除后仍保留条目，重进不新增。 |
| 5. 事件持久化 | 实际点 50805101 的无代价分支和物品代价分支，验证不足时不可用、扣费和奖励最多一次。断在 2222 后重启定位当前关键剧情；再用第二层池 51011211→事件 50805111，选 140001191 的 140001102，验证 2223 中 preStoryId=140001191，实战 51100002 并回到事件。该步骤配置奖励选项 50841601 和奖励池 50806121。证据 `BaseRoguePool.lua:362–369`、`BaseRogueEvent.lua:162–177`、`BaseStorySimple.lua:104389–104419`。原客户端只决定可见条件和界面跳转，终止分支和惩罚待可信数据确认。 |
| 6. 场景 9 真战斗 | 在 `OfflineBattle` 通用入口加入场景 9 的 get_prepare/prepare/challenge 分发，复用当前真实怪群和原内核入口。先用 51100111 验证原战斗中的实际角色上场、地图及六敌、原内核输出帧/击杀/真实 HP，战后解码并实点领奖。再分别实打失败、手动退出和事件战，检查无固定胜负、真实 HP 状态与奖励，重复 seqId 不再加减。场景 9 不能落入通用主线首通/体力/经验处理。参考 `patches/lua/OfflineBattle.lua:425–490,502–517,644–689`。 |
| 7. 结算和长期回归 | 各实际路径验证主动放弃、失败结算和普通结局，然后验证隐藏结局与后续解锁。重复 settle 后不再发天赋或主题经验。检查原窗口显示结算分、记录时间、当前难度、章和全局 stats，与基线实包逐项对比；天赋、等级奖、周任务、动态、扫荡各验一次消费和持久化。结局和计分尚缺权威证据的具体分支不得作为完全复现验收通过。 |

**尚待证实的服务端权威规则**涵盖真实招募池及卡规范化、起手选宝数量与天赋修正、章节与商品和节点奖的抽样、重投与折扣、非战斗宝物效果、治疗与复活取整、跨战 HP 及战败/abort 的后果、隐藏结局条件组合、计分与经验天赋换算、动态及扫荡与周期重置。在取得同版本且用户授权的真实响应/原版录屏或规则来源前，可完成已确认的配置读取、协议和事务验收，但这些未证实部分不标为忠实复现。优先采集的无私人内容样本是一次完整开局的 2201/2202/2221/2220、实战成功和失败的 1503 内嵌结果、一次 2208/2209、一次有代价的 2222、一次跨章 2205 和一个结束时的 2205/2211。
