# 背包已证交易实施任务

原七阶段计划阶段3/4继续实施；用户最新决定是“保持原版要求，缺证据的分支暂挂，最后集中核对”。本任务实现已证的普通物品兑换/自选/职业自选/体力药和探索批量兑换，明确挂起未知池及实体奖励，不宣称整个背包完成。

工程 <WORKSPACE>/starfall-offline；分支 codex/full-offline-continuation；基线 9332ac631cfeaf30ce068d8481a2444381ce17e7（印章三项Important已修复并独立复审Approved）。主代理在设备做旧不可变8f54dcd账号验收，不得操作设备、私有档、资源或STATE。使用 subagent-driven-development、TDD、verification-before-completion。

证据：先读 outputs/codex-seal-bag-contracts.md 背包部分；核对 outputs/game-source-134405/BagService.lua、ItemTipsWindow.lua、AbyssExploreService.lua、AbyssShopWindow.lua、ActorService.lua、ActorData.lua、BaseItem.lua 及 build/protocol-current.proto:6418起。不要读取Proto.lua巨大单行，不把view_item当随机权重。

文件边界：新增 patches/lua/OfflineBag.lua、tests/lua/offline_bag_test.lua、tests/test_offline_bag_lua.py；修改 patches/offline.lua、OfflineBootstrap.lua、tools/rpc_coverage.py 和必要的接入/覆盖测试。可对OfflineEnergy.lua作最小纯结算接口抽取，用于同一事务里消费药品与计时，保留原ExchangeEnergyReq行为并加相应测试；不要重构其它经济模块或复制整段能源逻辑。需要额外共享接口先向主代理说明。禁止改原APK/UI资源/原Service业务规则。

接口：OfflineBag.new(store,session,...) -> handlers；所有经济变更同一 settle_once，bag:<Req>:<session>:<sequence>。使用指定itemUid精确选堆，不用itemId总量代扣其它堆；64位整数/字符串UID和uin都需精确保留。拒绝显式外来uin、过期/零库存/超量/非整数/负数；旧nil/0归属保持兼容。奖励叠堆也不能落入外来uin或已过期栈。先整笔验证再修改，失败零业务/回执/同步键变更。有效回执先于新规划验证，以便材料已耗尽后重放旧请求。

- [ ] UseItemReq 1304字段 itemUid/count/params(string)，items为DropTuple[]，真实BagService消费、原ActorData同步及时生效。以当前BaseItem的effect_value为奖项真源，普通物品tupleType=1真实入库存；选择params为原1-based索引，不把职业3误当职业ID。原发送nil序列化为"nil"，月卡为空字符串，按支持分支分别验证。
- [ ] 已证路径：type2 21000002×2→21000001×240；type202 21090502选"2"开2个→21100001×2；type205 21090102选"3"→21173105/21173205/21173305各1；同结构普通物品自选/职业箱可按原表解析，奖项必须整组验证后提交。type203固定普通物品箱只在实际配置全部是已支持普通奖项时开放。
- [ ] 体力药仅接入原BaseItem/现有OfflineEnergy所证的确定兑换；21110001/03+30、02/05+120、04/07+60、06+300，1650上限来自70010003。1620+30成功，下一瓶零修改拒绝。useLevel、指定堆过期、自然恢复/计时/零体力边界与ExchangeEnergyReq保持同一算法，避免嵌套settle/重复扣堆或先刷新后失败。响应仍须真实DropTuple。
- [ ] BatchUseItemsReq 1311 itemUid2Count map：仅已证探索type107，21000311/12→21000301，21000313–17→21000302，各1:1。整批选堆消费、奖励汇总，多条中任意非法整批零修改。不可扩大为通用批量自选箱。
- [ ] SaleItemReq 1305：本锁版BaseItem没有salePrice，按明确“出售单价缺证据”暂挂；不加人工价格或用出售正例夹具冒充真实可用。UseItem未知225…多候选/兑换池、tuple2角色/3徽章/4时装的创建/重复转换，以及月卡/通行证券权益，均本任务暂挂并列原因。21090055为3枚徽章，绝不可当普通ItemInfo或空属性徽章发放。后续实体奖励实现后可单独解除这些有据但未完成的分支。
- [ ] 暂挂沿用印章 _offlineDisabledReason 内部元数据与-1000提示，不返回假成功空包；元数据不进入protobuf。需要确保被拒请求不触发Bootstrap提前体力写档/库存通知。真实支付仍禁用，不修改旧模块的原行为。
- [ ] 回归先RED后GREEN：使用原BaseItem/真实OfflineProfile/原BagService与ActorService消费者，不只断言桩数据。覆盖以上正例、参数越界、指定UID而非跨堆代扣、64位与外来uin、删除堆、叠堆/有效期、使用等级、原UI库存通知及两条批量调用消费、同会话重放/重启/跨档隔离、完整失败回滚。
- [ ] 先聚焦，再提交前全量标准测试；沙箱Lua/MSYS/端口权限失败直接同命令require_escalated，使用独立build/pytest-bag-evidenced临时目录。更新覆盖台账区分接入/partial/暂挂；只提交所属代码/测试，不包含根STATE、私有资料、资源或其它未跟踪文件。

报告 outputs/codex-bag-evidenced-report.md：证据与各支持/暂挂分支、RED/GREEN命令及真实输出、全量结果、变更文件、提交SHA、自审与疑虑。仅向主代理返回DONE/疑虑、提交、一行测试及报告路径；主代理生成diff交独立规格+质量评审后才实机部署。
