# 战斗普通掉落缺证分支在扣费前暂挂

完整离线计划继续收口既有空掉落占位。工程<WORKSPACE>/starfall-offline，基线00054202019888280dc5043a5d0961512e53c817（源码等同已Approved的6986cf6，新增提交仅状态与计划文档）。用户：“保持原版要求，缺证据的分支暂挂，最后集中核对”；“不是以空回包、快照展示或局部纵切代替完整游戏”。

证据先读 outputs/codex-battle-progress-contracts.md、outputs/codex-implemented-rule-boundaries.md 第6项、docs/original-rule-gap-register.md。实际RPC是PrepareBattleReq（不是PrepareStageReq）与ChallengeStageReq。当前OfflineBattle.lua:441的备战先consumeItem并save；:662结算无论stage.drop_reward/drop_reward_activity是否引用组，:775/781总返回空itemDrops/activityDrops。冻结BaseStage中50130101等资源关明确引用22030101/22130101，reward_show四段元组最后是提示类型而不是数量，原组分配/抽样表未找到。不能以空收益或预览条目替代。

范围：OfflineBattle.lua、最小必要OfflineBootstrap.lua前置接入、相关Battle/Bootstrap/台账回归；如需原已有能量纯函数可说明，不能改经济规则/其它系统/原资源/STATE/设备。没有实现原掉落引擎前，仅对此缺证真实分支明确暂挂；已证没有普通掉落组的主线（如50110102）、已支持剧情、霜冻独立处理器等继续走各自真实原路径。远征scene6的实验重建另列待收口，不借本任务宣告其原版已完成。

- [ ] 先RED用真实BaseStage与真实OfflineProfile：50130101的合法sceneType请求会在备战消费原体力并落档；旧结算可以成功通关但正常/活动掉落为空。针对真实普通/活动组分别构造回归，证明不是只改文案/台账。准确读取配置，不把reward_show当奖品，不猜数量/倍率/失败退费。
- [ ] 新备战命中未证普通或活动掉落组时，必须在扣体力/任何其它cost、递增nextBattleSeqId、写battlePrepares、改关卡或发进度事件之前拒绝，给具体短理由（符合原448逻辑宽提示框，如带一个实际组ID说明缺分配表）。不能先开打结算才说不给收益，不能让首通奖掩盖普通收益缺失。
- [ ] 绕过备战直接提交尚无持久回执的相同缺证结算，也在任何mutator/first_reward/进度/任务/回执之前暂挂，胜负/abort都不自定掉落或失败经济规则。已有成功的持久battleResults/processed_battles和内存prepareResponses优先恢复，不重新抽取、扣费或重写历史结果；原旧档不迁移成假新掉落。保持现有场景不匹配校验与章奖修复。
- [ ] Bootstrap在这些明确暂挂请求之前不能独立energy.sync_time写档；现有Battle模块级“零写”不能冒充RPC整体零写。用到期的真实能量恢复状态证明暂挂时主档/备份/revision/库存/回执全保持。合法新备战的自然恢复与原cost继续正常，不能粗暴跳过所有Battle请求的时钟而造成可用体力不足。选择最小清楚的只读预检/分支接口，复用原检查，不建通用策略框架。
- [ ] 原Net/MsgWaiter仍按真实-1000与原因提示处理，不调用成功、不开新战斗、不伪造结果窗口。核对BattleService.lua:23的原发送者以及成功分发分支；资源备战非竞技路径本来无专属errorCallback，若原UI无需其它清理则不引入新钩子。需要适配时须有真实原闭包测试依据，不能通过重开界面清掉等待来宣称正常。
- [ ] 先RED再GREEN，真实Profile文件、原配置、原BattleService/Net或现有Bootstrap消费者测试。至少覆盖：普通组、活动组、两者都有、已证无组合法备战/结算、合法体力恢复、当前真实cost不足、直接未准备结算被挂、旧已结算结果重放、原内存Prepare回包重放、不同槽位和场景、无成功通知/进度记账。既有Frost/主线/章奖/Seals回归必须保持。不要把老Prepare跨重启幂等或整个通用时钟链宣告本次全覆盖，阶段7另审仍需如实记录。
- [ ] 两个RPC保留已接入但标partial（此前旧口径implemented_local的覆盖数会下降，必须如实反映）；台账备注应指向已证路径和缺证掉落组。未增加普通掉落实现的数量，不用禁用所有战斗代替模块实施。聚焦后完整标准测试、自审/diff --check、仅提交所属源码与测试，不含根文档/私有数据。

报告 outputs/codex-battle-reward-evidence-boundary-report.md，含准确原请求/配置/消费者锚点、RED/GREEN与完整输出、影响分支、拒绝零写范围、仍有时钟/幂等欠账、提交与疑虑。短答状态/SHA/测试/报告，等待独立规格和质量评审后部署。普通沙箱已知Lua/MSYS权限失败按原命令受控提权，独立build/pytest-battle-reward-boundary。
