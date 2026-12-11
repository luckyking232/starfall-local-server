# 「噩梦投影」场景 34 原战斗宿主验证

冻结客户端 134405 的战斗服分支在独立 Lua 5.4 进程成功运行了三组世界 BOSS，共六场自然结算。每场分别走原同步循环和每批最多 32 次原更新的协程，两条路径的完整结算与阶段、召唤轨迹相同。最短 303 帧，最长 2206 帧，最长自然局进入第 3 段。第 4–7 段和 5400 帧结束条件有冻结配置及源码证据，本轮没有在自然长局达到。全部局均自然团灭且首领存活。 [原入口、协议与配置契约](codex-world-boss-contracts.md) [宿主探针](../build/codex-world-boss-runtime-research/probe.lua) [线格式验证结果](../build/codex-world-boss-runtime-research/wire-summary.json)

## 输入与来源

- **来源和隔离。** 从官方 134405862109014364 Bundle 的 TextAsset.m_Script 使用原头字节。现有 341 个 Arena 导出原模块和 66 个宿主回转件复用；目录还含 provenance.json，不能把它计成第342个模块。世界 BOSS 自有配置等缺件直接从同一快照的逻辑或配置 Bundle 取，验证 Bundle 清单的 MD5 和长度。实际六场共读 78 个模块，全部逐一比较现有 opmap 拆出的指令与宿主重组后的反汇编指令，另保存原字节与宿主件各自 SHA-256。探针的模块加载只有二进制路径，`Proto` 也直接执行冻结字节码。原 Android 头只在临时宿主回转输入里加 0x54，官方原件完整保留，未部署设备。 [提取和回转](../build/codex-world-boss-runtime-research/prepare.py) [字节证明](../build/codex-world-boss-runtime-research/modules.json) [实际模块清单](../build/codex-world-boss-runtime-research/required.txt)
- **运行边界。** 新进程内两个私有环境分别创建原模块实例，使用独立 `_G`、缓存和标准库表。原服务端对分片配置的加载适配只合并对应原移动端数据分片。无客户端显示、网络、文件和计时器对象注入。比较宿主的全局哨兵、`package.loaded`、标准库表和随机序列，运行间均保持；私域 `math.random` 命中次数为 0。同步跑原 `BattleMgr.InitBattle` → `BattleControl.Start`；分批跑原 `DealPreBattle` 后逐次调用原 `UpdateProcess`，原 `Stop` 生成 `MessageSendToGameServer`。观察器转调原逻辑，查看阶段、出怪、新单位及结果，没有替换种子、HP、胜负或伤害计算。测到独立初始化和批循环最慢的整次 resume 约 0.50 秒，当前实现只是宿主的可分批验证，设备帧预算需要另测。 [原加载路径](game-source-134405/BattleMgr.lua#L55) [原同步](game-source-134405/BattleControl.lua#L37) [原输出](game-source-134405/BattleControl.lua#L550) [探针和一致性断言](../build/codex-world-boss-runtime-research/probe.lua)
- **组队和位置。** 使用本地虚拟玩家标识 910000001，左方实体 UID 为 9000000000001 起，保留 int64，避开小于 10000 的棋格区和原 `10001+` 自动实体编号。队长选第一张，`burstId=1001`，额外印章、图鉴、徽章、藏品增益均为空。弱队为卡 10000101 @ 604，等级 1、突破 0、觉醒 0、普攻等级 1、原计算 HP 978。强队和治疗防御队各 8 张，等级 340、突破 4、觉醒 5。等级上限逐卡取 `BaseCardQualityUp.card_level_max`，查冻结成长行；技能从原卡配置恢复，以原技能升阶表的存在、等级上限和突破要求为准。原普通技能查询表的等级 0 是未养成状态，用在线格式携带时原战斗会查不存在的 0 级行，本探针改为可培养的 1 级原配置。每张卡的初始 `hp=maxHp` 用原 `CardData.CalculatorCardAttr`，不增添免死或跨局血量。格子按原 `BaseMap.role_site_type` 位图逐张校验，8 人上限由团队 60 级原配置支持。 [技能起始和成长](game-source-134405/CardData.lua#L105) [属性算法](game-source-134405/CardData.lua#L231) [技能入队消费](game-source-134405/BattleUnit.lua#L720) [突破表](game-source-134405/BaseCardQualityUp.lua#L71) [站位职业位图](game-source-134405/FormationWindow.lua#L1496) [上阵人数](game-source-134405/FormationData.lua#L47)
- **战斗请求样本。** 强队分别验证 `extData="50700001"/"50700002"/"50700003"`，对应 stage 50720001/2/3、右方怪物组 50281201/11/21 和战内组 101/102/103。三组用地图 10710、`limitFrame=5400,quickBattle=false,sceneType=34`。右方 `uin=0,unitList=[]`，由冻结组和配置生成初始站位、技能及 HP。每场复用本项目既有战斗金样中的 4096 个种子值，固定序列仅作宿主对照，按小端 signed int32 拼接的 SHA-256 为 `8f8cb499a79ccf09132a3897a51fca59c0530225012f8807352e9000999599fc`。它不是本期原服应答的种子证据。 [阶段选择](game-source-134405/BattleData.lua#L337) [右方展开](game-source-134405/BattleData.lua#L441) [关卡表](game-source-134405/BaseStage.lua#L147938) [种子来源](../patches/lua/OfflineBattleFixture.lua#L65) [强队完整输入](../build/codex-world-boss-runtime-research/strong-phase1-input.json) [治疗防御完整输入](../build/codex-world-boss-runtime-research/healing-phase3-input.json)

强队卡 ID／站位依次为 10000101／604、10000134／606、10000104／104、10000118／303、10000109／605、10000115／703、10000116／205、10000125／607。治疗防御对照用原配置里有恢复、护盾或分担能力的阵容，多带一位薇，八卡为 10000223／604、10000147／603、10000131／605、10000167／606、10000133／303、10000173／304、10000164／305、10000116／306。P1、P3 各跑一次该阵容，不外推阵容覆盖。 [卡及技能原配置](game-source-134405/BaseCard.lua) [治疗／防御输入](../build/codex-world-boss-runtime-research/healing-phase1-input.json)

## 实际结果

召唤组计数来自原场景 34 调度将条目标为已处理的次数，增加实体数来自任何原召唤路径的 `AddUnit`，本次全在右方，可能含首领技能触发。前者给出调度证据，后者给出实际生成证据，不能拿两者相除当规定出怪数。双方末态计数来自 `teamState1/2.cardStates`，是原协议记录的非召唤单位。各局 `abort=false,win=false` 且 `killMobCount=0`。 [原召唤流程](game-source-134405/BattleAction.lua#L1541) [末态、伤害和时间轴条目](game-source-134405/BattleControl.lua#L283) [原胜负条件](game-source-134405/BattleScene.lua#L1264)

| 输入 | 关卡 | 最后帧／协议秒 | 段数 | 调度组／新增召唤 | 末态条目 左／右 | `totalDamage` = 左侧 `unitDamage` 合计 | 伤害条目／单位记录／记录内技能 | 完整战报 B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 弱队 P1 | 50720001 | 303／11 | 1 | 0／0 | 1／1 | 63 | 2／2／1 | 8,467 |
| 强队 P1 | 50720001 | 2099／70 | 3 | 12／56 | 8／1 | 136,695 | 9／65／137 | 13,096 |
| 强队 P2 | 50720002 | 2061／69 | 3 | 16／56 | 8／4 | 84,694 | 12／68／282 | 15,424 |
| 强队 P3 | 50720003 | 2006／67 | 3 | 12／84 | 8／1 | 76,910 | 9／65／122 | 12,878 |
| 治疗防御 P1 | 50720001 | 2082／70 | 3 | 12／56 | 8／1 | 169,983 | 9／65／134 | 13,058 |
| 治疗防御 P3 | 50720003 | 2206／74 | 3 | 12／98 | 8／1 | 129,526 | 9／65／153 | 13,311 |

强队 P1/P2/P3 各自实际观察到第 1 段 frame 0，配额 780，随后第 2 段 frame 781 和第 3 段 frame 1532，配额均为 750。第 2、3 段分别出现阶段开头、90、180、270 帧处的组调度，重复同帧时顺序按原表 ID。组 102 每个阶段是 8 行，组 101/103 是 6 行。样本中的 P1 首领有效攻击／防御从 362／450 变为 724／900、1629／1350；P2 从 107／408 变为 214／816、482／1224；P3 从 241／246 变为 507／492、1246／922。它们是原引擎在该帧看见的总属性，包含同时存在的技能和战内状态。P1 强队的首领终局 HP 为 89,999,863,305/90,000,000,000，其他场次首领亦存活。不需要用逐局共享血池来解释这些值。 [阶段帧推进](game-source-134405/BattleControl.lua#L122) [右方重算](game-source-134405/BattleScene.lua#L1092) [属性计算](game-source-134405/BattleUnit.lua#L3249) [原冻结七段、后四段配置](game-source-134405/BaseWorldBossPhase.lua#L2) [强队 P1 轨迹](../build/codex-world-boss-runtime-research/strong-phase1-trace.json) [强队 P2 轨迹](../build/codex-world-boss-runtime-research/strong-phase2-trace.json) [强队 P3 轨迹](../build/codex-world-boss-runtime-research/strong-phase3-trace.json) [治疗防御 P3 轨迹](../build/codex-world-boss-runtime-research/healing-phase3-trace.json)

## 1503 输出真源与原线格式

原实时客户端和冻结战斗服分支拼 1503 内容时，场景 34 都将原 `BattleData.leftTotalDamage` 直接写入 `BattleCompleteData.totalDamage`（字段 15，int32）。`BattleUnit.SaveDamage` 累加正伤害，召唤如有来源可回记给召唤者。原结算窗口直接读响应中的 `battleData.totalDamage` 来滚动显示伤害。本次六场的左方 `unitDamage[].damage` 求和碰巧等于该值，但单位伤害表另有编制筛选，默认排除建筑和召唤，求和作为核对，不代替总伤害真源。两边 HP/maxHp、frame、实体 UID、单位记录及记录下的技能均成功按原描述符逐字段往返，包括 900 亿级 int64 血量。六场的顶层 `skillInfos` 与 `manuallySkillDamage` 长度都为 0，普通技能留在 `unitRecords[].skillInfos`。这次自然局没有提供玩家手选总攻或手动操作记录。 [左方正伤害](game-source-134405/BattleUnit.lua#L4509) [单位表筛选](game-source-134405/BattleControl.lua#L300) [总伤害写入 1503](game-source-134405/BattleControl.lua#L447) [结算界面读取](game-source-134405/BattleFinishWindow.lua#L276) [原协议字段](../build/protocol-current.proto#L1361)

从原 `Proto` 字节码读出内嵌 Schema，与 `protocol-current.proto` 的 35 个战斗相关传递声明构造描述符并比较，字节相等。用 protobuf 对六场的 `BattleCompleteData` 和 `ChallengeStageReq` 正文编码、解码再编码保持一致，并校对 `BattleRecord.data` 的嵌套正文。另构造原协议的 1902、1901 请求与应答，以及 1503 响应结构证明可编码。本轮没有调用 APK 的 protobuf native 库、网络转发或官方战斗服，也没有给 `initMd5` 填入未经核验的值。1902 的回应和 101503 的外层是合同样本，无设备或线上采集含义。 [原 Schema 源](../build/codex-world-boss-runtime-research/original-schema.proto) [复算代码](../build/codex-world-boss-runtime-research/wire.py) [结果摘要与哈希](../build/codex-world-boss-runtime-research/wire-summary.json) [一份完整结果](../build/codex-world-boss-runtime-research/healing-phase3-result.json)

原服务器模式会从 `SavedCompleteData` 读已存技能操作，原实时客户端有玩家操作、自动总攻设置和表现帧路径。原服务器若遇战败时的 K.O. 技能会清场上左方生命，客户端在死亡动画及窗口回调阶段封结算。在 APK 对照前，不能把宿主的同输入同步/分批一致性扩成与原实时客户端逐帧一致，尤其是技能选择、撤退、队伍尚存但触发时限，以及请求中的版本与摘要。 [读取已存操作](game-source-134405/BattleData.lua#L357) [双方技能分支](game-source-134405/BattleControl.lua#L105) [结束分支](game-source-134405/BattleControl.lua#L146) [客户端发包](game-source-134405/BattleService.lua#L99)

## 原窗口与九期配置的可达性

原客户端从主页「噩梦投影」活动图、日程活动条目 70900105、总榜同名标签跳转到 `WorldBossWindow`。主页先经 3002 缓存赛程，日程走 1510 字段 14，榜单走 3004。主窗的本期首领、魔物列表、模型与编队关卡均按回包的 `schedule.phase` 找唯一 `BaseWorldBoss` 行。公告时可显示上期榜或关闭样式，挑战时显示本期倒计时和挑战按钮，结算／关闭收起入口。按钮刷新 3001 后只在 FIGHT 转入原 Formation。 [主页拉取](game-source-134405/HomeWindow.lua#L966) [主页活动图](game-source-134405/HomeWindow.lua#L1110) [日程入口](game-source-134405/ScheduleWindow.lua#L923) [榜单导航](game-source-134405/RankingWindow.lua#L355) [取期和原关](game-source-134405/WorldBossMgr.lua#L1) [当前视图](game-source-134405/WorldBossWindow.lua#L245) [开始挑战按钮](game-source-134405/WorldBossWindow.lua#L365)

冻结原 UI 的绑定及点击处理只提供挑战、排名、奖励、商店和魔物详情。两个 `type` 控制器用于呈现当前赛程状态，没有原 BOSS 或期次切换入口。九期是冻结配置的数据覆盖，共三组战斗，原页每次仅显示一个 `schedule.phase`。以本次 2026-12-08 21:24（UTC+08:00）的任务时钟对配置，处于第 7 期挑战窗口，使用行 50700007、关卡 50720001；这是按配置推导，现有归档只证明第 6 期关闭快照。离线要让用户随时进入完整九期，需要明确的本地历史期次选择入口，再把所选期次交同一原窗口。宿主 P1/P2/P3 的 `extData` 取行只证明三组战斗模型，并未验证任何历史选择交互。 [原窗口控件](game-source-134405/WorldBoss_WorldBossByName.lua#L8) [原挑战控件](game-source-134405/WorldBoss_Main_BattleTypeByName.lua#L3) [原详情点按](game-source-134405/WorldBossWindow.lua#L111) [第 7 期配置](game-source-134405/BaseWorldBoss.lua#L194) [九期及归档证据](codex-world-boss-contracts.md)

## 下一生产简报可采用的边界

| 原路由 | 本地首个可验收的形状 |
|---|---|
| **1902 → 101902** | 原窗口请求 `{sceneType=34,stageId,prepareStoreSceneType=34,quickBattle=false}`。返回原 `info=StagePrepareInfo` 带本槽的 `uin,uid,stageId,sceneType=34,cardUid2Pos,buildUid2Pos,leaderCardId,burstOrderSetting`。原共用结构容纳 `teamState1/2`，首次可用正常空状态。保存查询独立于主线和竞技，切期核当前期的关卡映射。样本中的 `uid=34` 是本地储位标识候选。 [原发送及观测](game-source-134405/FormationService.lua#L9) [公共阵容协议](../build/protocol-current.proto#L4375) [已验证的应答样本](../build/codex-world-boss-runtime-research/strong-phase1-GetStagePrepareInfoRsp.pb) |
| **1901 → 101901** | 原编队提交 `sceneType=34,stageId,prepareStoreSceneType=34` 加真实卡和位置、队长与总攻顺序。槽内生成稳定的战斗 seq，按本地有效期和精确原关绑定输入快照。返回 `initData{sceneType=34,stageId,mapId,extData,limitFrame,randomSeeds,actorLeft,actorRight,quickBattle=false}`。地图 10710，右方以怪物组启动，`extData` 必须是赛季玩法配置行 ID 的数字字符串。客户端立即进入原实时战斗，不套用竞技先结算再展示的入口。 [原确认发送](game-source-134405/FormationWindow.lua#L3000) [原启动分支](game-source-134405/BattleService.lua#L54) [已验证的应答样本](../build/codex-world-boss-runtime-research/strong-phase1-PrepareBattleRsp.pb) |
| **1503 → 101503** | 原客户端上送同 `seqId,stageId,sceneType=34,win,abort,costTime,clientVersion,battleData`。冻结协议有 `initMd5`，原服值和验证策略待证。先验证与准备时的槽、期、关卡、双方快照、种子和来源一致，拒绝裸报伤害。按可验证的原结果返回 `stageId,sceneType,win,battleData` 供原结算和原报告。完整报告里的计分用 `totalDamage`。最高伤害及当时阵容在同一提交中随可信自然局单调更新，只有严格提高才替换本地最佳，平局保留原条目作为明确的本地处理。成绩记录与 `win` 区分，正常团灭依旧有伤害。重复 seq 返回原回执并禁止重复推进，错槽/错期、取消/断线未经确认的场次不认成自然完赛。原公共掉落、邮件、库存进度与本域战报事务独立。 [客户端原包形状](../build/protocol-current.proto#L1405) [原单次最高规则](game-source-134405/BaseWord_cn.lua#L65900) [自然局正文样本](../build/codex-world-boss-runtime-research/strong-phase1-ChallengeStageReq.pb) |

原右方怪物与召唤 UID 由战斗场景生成，实测首领 UID 为 10002 或 10009–10012，不应提前替换或与左侧账号卡 UID 冲突。原 `BattleInitData` 要求内层无 map，发送的卡单位为序列；1902/1901 请求的阵容映射是另一层协议。场景 34 本地 BOSS 与本地榜明确标注，归档中的玩家身份保留只读。精确服务器结算验证与原客户端对账、晚段压力、日切时刻、取消的领奖关系、3003 单次分档、排行并列/分位和邮件派发仍待补证。配置所给 5400 帧上限和后四段强化规则可以保留，原 UI 应实测覆盖到可达阶段。 [场景 UID 分配](game-source-134405/BattleScene.lua#L699) [UID 查找](game-source-134405/BattleScene.lua#L610) [纯序列初始化](../build/protocol-current.proto#L1291) [运营和归档边界](codex-world-boss-contracts.md)

## 复现

在项目根目录运行下列命令，依赖本机已有 Lua 5.4.8、Java/unluac 和 Python protobuf。Windows 普通沙箱首次启动 Lua 返回 WinError 623，受控重跑同一条命令通过。脚本和输出都在报告所链的专用 `build` 目录，原项目代码、测试、设备和服务器均未变更。

```powershell
python -B build/codex-world-boss-runtime-research/prepare.py --observed
$lua = 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe'
$probe = 'build/codex-world-boss-runtime-research/probe.lua'
$repo = (Get-Location).Path
& $lua $probe $repo run weak 1
& $lua $probe $repo run strong 1
& $lua $probe $repo run strong 2
& $lua $probe $repo run strong 3
& $lua $probe $repo run healing 1
& $lua $probe $repo run healing 3
& $lua $probe $repo schema
python -B build/codex-world-boss-runtime-research/wire.py
```

每场产出输入、完整结果和同步／分批轨迹。保留两组原始战斗上下文，后续 APK 核对可重用它们的非空种子、卡牌成长和合法站位。 [弱队](../build/codex-world-boss-runtime-research/weak-phase1-result.json) [强队 P1](../build/codex-world-boss-runtime-research/strong-phase1-result.json) [强队 P2](../build/codex-world-boss-runtime-research/strong-phase2-result.json) [强队 P3](../build/codex-world-boss-runtime-research/strong-phase3-result.json) [治疗防御 P1](../build/codex-world-boss-runtime-research/healing-phase1-result.json) [治疗防御 P3](../build/codex-world-boss-runtime-research/healing-phase3-result.json)
