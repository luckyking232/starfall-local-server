# 原版远征的缺证边界

用户持续要求完整原客户端离线版，并明确缺证分支暂挂、最后集中核对。既有OfflineExpedition把主线关卡拼为50900101–4、换波、30天周期，虽然曾注明localSimulation，仍占用了原场景6入口。原BaseExpedition指向50002001–4、50002101–4，冻结BaseChapter/BaseStage没有这些原章关。用户没有授权把远征改成自创玩法。此任务收口原默认路径，不把暂挂算远征已经完成。

实施基线在成员模块独立批准并由根记录后指定。先读outputs/codex-implemented-rule-boundaries.md第5节、docs/original-rule-gap-register.md及outputs/codex-battle-record-contracts.md。后者能说明旧本地实验的记录结构，不是原远征关卡证据。原源码/配置/归档只读；不访问真实服务器。

## 预期行为

- 默认原版路径不再初始化或迁移出新的本地重建远征，不按30天凭空刷新、不向原TableData注入实验章、关、波次地图，不把已有localSimulation数据发布成原服关卡。保留所有既有存档字段、物品、角色和交易回执原文，不删除旧研究或正式档，不回滚历史收益。
- 对场景6的GetStagePrepareInfoReq、PrepareBattleReq、ChallengeStageReq在任何体力时钟、扣费、队伍锁定、次数或奖励写入前明确暂挂。原GetExpeditionInfoReq若没有已核证真实归档/原配置状态则明确暂挂，不能成功空列表或返回合成章。若确有真实归档，可保留其有出处的只读历史信息，但不让快照冒充可玩远征；报告必须列出来源与缺失运行规则。
- GetExpeditionRewardReq目前未接入，原领奖表仅给名称/星数而无实际奖品。接成明确缺证理由，不能固定成功空奖励。登记对应证据；按实际行为选择partial或disabled_with_evidence，不把全部拒绝写成完整实现，既有通用场景仍正常。
- 旧实验记录与回执不可变。若原样恢复某个旧第一波成功会含nextInitData并自动开出另一段自创战斗，不能在原默认路径重新触发它，也不能删字段后假装回执原值。对这类路径明确说明旧实验不代表原版、暂不能回放；原始数据仍保留供最终集中核对。不得新增默认原客户端可绕过的研究开关；不在本任务造新的实验菜单或模拟原远征。
- Bootstrap外层也要零写：尤其共享GetStagePrepareInfoReq的scene6分支，不允许先energy.sync_time再拒绝。其它场景的原编队、主线、霜冻和派遣不受影响；新主线备战正常时钟/扣费与已有战果只读重放保持。明确提示短且能在原448px浮层完整显示。

## 实施与验证

1. TDD RED证明新profile启动/原远征查询原先生成实验状态，场景6请求原先可推进拼接关/波次或扣资源；用真实Profile/主备字节、revision、事务与配置表注入计数。设已到恢复点且跨日时钟，覆盖整个原Net/MsgWaiter/FormationService与BattleService消费；说明宿主codec与原APK边界。
2. 已有实验profile用真实已保存双波样本或最小同结构夹具，验证拒绝不会改其原状态/回执/奖励/角色，不发nextInitData/成功战果，不生成新记录；原默认读不能把其synthetic stage当真实。保留原模块已审纯数据用途时不得出现重新开放旁路。
3. 新拒绝、读历史、重复请求、新实例/多槽及失败原子性有必要回归；无组主线50110102、霜冻与派遣作受影响正对照。没有理由不重复全套；修改后跑一次完整标准并按失败/新变化决定后续检查。
4. 范围限OfflineExpedition、必要Bootstrap/Battle/Exploration绑定、覆盖工具/缺证登记/相关测试与加载清单。不要改Profile事务核心、原解包Lua/资源、STATE/SDD、设备或私档。删除旧实验生成代码时测试依新规格更新，不用测试专属开关保留默认生成，也不抹去Git和研究证据。
5. 自审、git diff --check，只显式提交任务文件，报告outputs/codex-expedition-original-boundary-report.md UTF8 LF：RED/GREEN、真实/实验来源、保留数据、所有入口时钟/配置注入验证、路由状态、测试/提交与未证清单。交独立规格+质量复审，根用不可变包做原UI拒绝/可返回及其它真战斗正对照。

全部原版远征仍在总计划中，待补证原章关、怪物/波次、轮换、星数及奖品再恢复，不能以这次禁用或旧本地实验代替最终玩法交付。
