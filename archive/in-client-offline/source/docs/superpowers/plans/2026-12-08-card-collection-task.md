# 成员图鉴、关注与事迹的有据状态事务

完整原客户端离线计划继续，用户要求缺证分支暂挂、末尾集中核对。此任务待招募缺证边界独立批准后实施，基线届时由根指定。先读outputs/codex-card-handbook-contracts.md（35个关键锚点）与原CardService/StoryCardStarWindow/StoryWindow/CardListWindow/CardMgr/CardData，不能只按RPC名字实现。四个写请求暂无同版成功捕获，但客户端与配置给出的确定规则可以实施；隐藏/歧义组合按实际证据暂挂，不推测额外服务器规则或成功通知。

## 范围

可新增OfflineCardCollection领域模块，注册ActivateHandBookGrowReq、FetchHandBookRewardReq、SetCardFocusReq、ClickCardStoryEventReportReq，并最小改Bootstrap/Archive/加载清单、覆盖/缺证台账及必要测试。不得改原解包窗口、CardData数值、Profile格式/事务核心或其它玩法。独立库存奖励复用OfflineBag已审纯函数；原卡册基础属性与power不重复计入图鉴加成。

1. **图鉴单步成长。** 正ID只能是当前activeHandBookGrowId的配置next，0进度对应24040101。可用星为所有持有卡grade之和减已激活配置前缀star_cost，校验链、身份、顺序、星足且未达末尾。一次有效正ID仅更新actor.activeHandBookGrowId，原响应是完整ActorInfo，由CardService.SaveActorData消费。原0请求是“激活全部”，不可误作首节点；跨组/末尾批量边界仍缺样本，0整笔明确暂挂。非法/跳点/回退/星不足/终点零写。完整ActorInfo旧回执必须保历史原值，投递时如有必要只读投影当前Actor，不能旧回应覆盖更新的名字/头像/成长。原窗口/详情/编队/战斗handBookGrowId只消费一次；不得改基础属性或所有卡power制造重复加成。
2. **图鉴普通全领奖。** 请求无参数，扫描所有已持有未领卡（缺handBookReward兼容false，既有true保留），每张可核对BaseCardHandBook.first_reward。原表普通条目均20欧泊，牌册标志与库存在一笔事务内。出现无配置、隐藏/未开放等未证卡混入则整笔暂挂，不部分领后让原回调标记全册。无待领、同状态及重复新序号零写；同键历史回执首先兼容。原响应rewards走GetItemTips，库存走已审同步；卡标志由原回调更新，通知时序不得破坏发起时持有表引用。精确原服元组拆分/推送尚缺捕获，在报告标明所用客户端兼容映射及边界，不伪称已抓原包。
3. **成员关注。** CardInfo.focus与账号看板showFashionIds不同。持有cardId+严格bool按期望值赋值；0,false全清，0,true/非持有/非法类型拒绝。旧档缺focus作false。同状态/空全清零写；多卡互不影响，不改任何物品/属性/看板。原单卡回调取反，不能在回调之前向ActorData广播新focus导致反向。用真实原Service/回调检验同帧、快速重复及迟到不同waiter，不靠立即读取存档替代可见排序。只有真实复现问题才做最小兼容适配。
4. **事迹集合。** infos[]中缺省/零uin按当前账号处理，显式外来64位uin拒绝，不能tonumber浮点洗身份。仅已持有卡和原配置可达的整数事件；默认/已拥有同卡时装路径有捕获与UI证据，故事85010001–4、语音及未拥有预览需逐项按原解锁/配置关系判定有无足够依据，不直接把任意已知ID当合法。缺证组合整批暂挂，结构错/外来账号整批拒绝；无奖项/属性变化。按卡归并集合，保留已有事件/身份，空批/完整重报/重复ID不落盘。读路由storyEventsDirty与Archive.merge_snapshots的infosDirty须兼容，历史已脏状态不可被旧快照回灌。不得将本模块写入剧情档案ClickStoryEventReportReq的另一套状态。原CardMgr/CardListWindow两个缓存参数异常需复现原UI消费后决定最小修复，不能只宣布持久正确。

## 共用约束和验证

- 所有新RPC在Bootstrap预处理前避开可落盘energy.sync_time，验证到恢复点及跨日条件下拒绝/无变更/暂挂/旧回执全链零写。采用本工程已审uint32 sequence规范化与精确64位身份规则，不复制旧Growth的tostring(float)幂等键缺口。正常变更统一settle_once且旧回执优先；回执本身不可变、跨槽/会话隔离、返回对象不别名缓存。
- TDD先RED再实现。使用真实Profile和文件/备份字节、实际原CardService/Net/MsgWaiter/相关回调消费；清楚标注宿主codec/Unity替身范围。有效单步/全领/关注/读标、无变更和拒绝、同键重放、新实例/导入迁移、旧响应晚到及库存/卡册/账号缓存全部需有针对性断言。不是每个分支都需另写完整框架。
- 聚焦Profile/Archive/Bootstrap/Collection/受影响成长与战斗及覆盖后，完整标准测试、自审和diff --check，只提交任务文件。覆盖按每RPC真实完成/partial记录，路由数字不是系统完成；根后续以不可变包做原UI+强停冷启验收。
- 报告outputs/codex-card-collection-report.md：原证据到实现、明确暂挂、RED/GREEN、宿主与原APK边界、测试/提交、兼容/迁移风险。不得改STATE/SDD台账/设备/私档；主代理负责阶段记录与部署。未证批量/隐藏分支留集中核对，不再次要求用户选择自创规则。
