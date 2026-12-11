# 已拥有角色的单份自选转换

完整离线计划阶段3经济与原UI奖励链的有证分支。工程<WORKSPACE>/starfall-offline，基线474177cbbedf8fc9702052098e3743a6f060eecb（印章UI适配独立Approved，262标准测试，设备由主代理另验）。用户：“保持原版要求，缺证据的分支暂挂，最后集中核对”。只实现本简报的确定性单份转换，不扩大为全部实体发奖。

先读 outputs/codex-entity-reward-contracts.md 与新增 outputs/codex-card-initial-state-evidence.md。原ItemTipsWindow.lua:833前后与BaseCard证实：同一已拥有角色，grade>=grade_max，或同convert_item的有效持有数量独立达到grade_max，各自触发change_item_full；否则change_item。不能把觉醒数与库存相加判断。10000117的grade_max5，正常奖为21070117×1+21000202×12，满额为21000202×28。

初始卡需另行补证：原18张level1/quality0/grade0卡的19个下发属性均可由冻结配置复算，但现有OfflineGacha构造43个计算键，且缺同礼包首次领卡与通知样本。因此本任务首次发卡继续明确暂挂，不能直接复制现有离线构造器作为原版证据。多份角色结算的逐份补偿边界也未证，count>1或奖项中角色数>1暂挂。徽章与时装实体的其它缺证分支继续原拒绝。原服精确DropTuple.uid/通知时序样本仍待最后核对；本实现同一已拥有CardInfo必须沿用其稳定cardUid作为协议身份引用，不新建/替换该卡，不声称逐字节原服回包已证。

- [ ] 原请求为UseItemReq的原自选角色包(select_type=2)；严格校验原UID、有效来源库存/归属、等级、选项及单份。首先RED证实当前已拥有单份仍被整体实体分支拒绝。支持真实21090005选项2的10000117，并按同一原表契约支持其他确定性已拥有单份选项；不强绑一个卡ID，不代替所有礼包类型。
- [ ] 在原bag事务内完成源包扣一与原BaseCard转换物全部入账。正常、grade恰等阈值、convert_item跨同itemId有效归属多堆合计恰等阈值分别正确；已有卡/时装/技能/穿戴/徽章保持，既有不同卡不受影响。外来uin、过期/零/负堆不当可用持有量。非法/材料不足/缺证/不支持整笔零写，Bootstrap此handler已有体力前置豁免要保持。
- [ ] 返回原DropTuple：item为tupleType2/cardId/count1/既有cardUid，isNew=false，changeItem为实际转换普通物品ItemTuple含真实库存UID与数量。不以成功空包或全改为普通物品元组绕过原角色展示。合法转换不新建CardInfo、不发送新角色/默认时装通知、不推进cardSyncKey；实际普通物品由现有原库存消费链同步。既有抽卡及其概率不改；抽卡与此来源两阈值语义是否相同未证，不能顺带改Gacha重复规则。
- [ ] 复用最小已存在背包纯函数/事务，不重构全工程奖励层。若导出新纯辅助仅为必要共享，并说明两个真实调用方；不能为未实现徽章/时装/多份先建框架。已持久成功回执在新的校验之前恢复，源已耗尽或配置现变也不重复消耗/发奖；新Profile实例、不同slot、等值浮点/整数序号规范、64位uin/物品UID/cardUid保持。
- [ ] TDD用真实原表、OfflineProfile真实磁盘/恢复、原ItemTipsWindow的选择/确认预览与实际BagService发送者及ActorData消费器（C#UI边界可替身）。覆盖首次/多份明确拒绝、普通与两个独立满额阈值、跨有效多堆、非法选项/过期/外来/数量不足、同步键/卡/衣柜不变、源UID不误复用、旧回执新实例重放与跨档。回执实际落盘、backup/revision不变要断言，不用identity桩当原生pb已验；原UI由主代理另验。
- [ ] 只改OfflineBag.lua及必要Bootstrap库存/通知最小接入（若无需则不动）、相应Bag/Bootstrap/台账回归；原UseItemReq仍partial，不增加“完整实体奖已完成”计数。不要改STATE、设备、私档、原资源或其它业务模块。源/测试独占，仅提交所属路径。
- [ ] 聚焦通过后完整标准测试；普通沙箱Lua/MSYS等已知权限失败原命令受控提权，独立build/pytest-owned-card-choice。自审、git diff --check、提交并报告。

报告 outputs/codex-owned-card-choice-reward-report.md，含原配置/消费者锚点、红绿命令和实际结果、完整测试、文件/提交、协议身份的推导边界及仍暂挂分支。短答状态/提交/测试/报告，交主代理独立规格+质量复审后才部署。
