# 印章已证规则实施任务

> 执行原计划阶段3/4，使用 subagent-driven-development、TDD、verification-before-completion；缺证据分支按用户本轮明确选择暂挂，最后集中核对。

工程 <WORKSPACE>/starfall-offline，分支 codex/full-offline-continuation；基线 e154a348fc0a9512a2d60a06797e8e392ade8cdd 已完成限定霜冻索引修复与独立评审。账号事务8f54dcd已过201测试及复审，主代理正在其不可变运行包做原UI验收；不得操作设备/私有档。

目标：实现真实配置足以证实的印章穿卸、保证成功的合成、已有合法成长状态的升级/突破/增幅，并把同一持久状态接入原角色属性与战斗。不是宣布全部印章系统完成。

文件：新增 patches/lua/OfflineSeals.lua、tests/lua/offline_seals_test.lua、tests/test_offline_seals_lua.py；修改 patches/offline.lua、OfflineBootstrap.lua、OfflineBattle.lua、tools/rpc_coverage.py 以及必要的对应接入/战斗测试。不要改已有Actor/Profile/其他经济模块；若共享纯工具确需改动先说明必要原因，不扩散重构。不要修改STATE、设备、资源、概率或原APK。

证据入口：outputs/codex-seal-bag-contracts.md 的“印章”部分给出140个精确锚点。原源码 outputs/game-source-134405/SealService.lua、SealData.lua、SealMgr.lua、SealWindow.lua、SealSynthesisWindow.lua、CardData.lua、BaseSealJob/BaseSeal/BaseSealBigLevelUp/BaseSealBigQualityUp/BaseSealBigAddUp.lua。多行协议 build/protocol-current.proto:8189起。先核对真实字段，不能按RPC名称猜参。

接口：OfflineSeals.new(store,session) -> {handlers,initialize_profile,...}；所有经济/穿卸写操作走现有 settle_once，键 seal:<Req>:<session>:<sequence>；多堆物品依实际UID/有效期消费，失败完全回滚；ItemTuple/DropTuple和完整职业行必须匹配原消费者，64位uin/uid不损失。

- [ ] 读取/初始化四职业1/2/4/5及完整SealWearInfo，保留归档其它字段。主代理真实只读归档观察到四行均为 `sealIds={}/bigSealLevel=0/bigSealQuality=0/bigSealAddUpLevel=0`（STATE对应归档），不得擅自把0改成1或赠送成长。缺行可补同一已证空结构；不把空结构算成长已开放。
- [ ] GetSealWearInfoReq/WearSealReq/TakeoffSealReq：Wear是该职业完整列表替换，校验职业、attr_type孔位、重复孔、所拥有且未过期的正库存。穿卸只改引用，不扣小印章。返回完整职业行，设置sealWearDirty，原SealService/SealData可消费并刷新。
- [ ] CompositeSealReq：依原字段/当前BaseSeal的 cost_seal/cost/next_seal_id/pro/cost_lucky/add_pro 结算。仅完成 **总成功率已由原配置保证100%** 的路径（基础100%或合法幸运符达到100%），如21171101×2+金币1000→21171102×1。count按原料枚数、2枚一笔，可跨堆，幸运符消耗按源配置；对应gainItems及库存必须一致。奇数、满级、不足失败零修改。
- [ ] **暂挂并明确解释**：成功率<100%的服务端批次抽样/随机来源、合成会消耗已穿戴最后一枚的服务器处理。不能擅定独立抽样、自动卸下或替换，也不能发假成功；这些受影响请求分支在事务开始前返回有证据的离线不可用原因。
- [ ] SealBigLevelupReq/SealBigQualityUpReq/SealBigAddUpReq：对已有合法非零成长记录按当前行累计成本、质量等级上限、突破边界及增幅门槛执行。1→3金币和21000501各1020；15/0突破成本按当前质量行；增幅按当前增幅行并校验level_condition。原0哨兵→首次非零写档的触发/初值仍缺原服证据，按用户选择暂挂，不可自行把0当1跳级收费或发放属性。
- [ ] 明确暂挂分支需在原UI给出具体原因（沿用离线专用-1000，不伪装账号封禁或成功空包）。如需Bootstrap支持 `_offlineDisabledReason`/证据元数据这一内部约定，可做最小接入及失败零事务/原错误分支不变的测试；元数据不进入protobuf业务体。不要将暂挂分支计为完整可玩。
- [ ] 构造Battle actorLeft前从profile.wearInfos填 allSealIds 以及 job:level:quality:addUpLevel，再让原CardData.CalculatorCardAttr处理。对普通角色正确生效，对其它职业、怪物、建筑不重复叠加；原编队、详情和Prepare使用同一状态。若原SealService还依赖卡牌变更通知/战力更新，按源代码与实际属性契约补齐，不靠重启刷新。
- [ ] 先写RED再实现：真实OfflineProfile/原配置、原SealService/SealData消费器、真实原CardData与Battle回归。覆盖各已证分支、非法/不足回滚、同会话重放/重启/跨档隔离、64位UID/多堆、暂挂零修改、其它职业与怪物无重复属性。
- [ ] 运行聚焦后完整标准测试；沙箱Lua/MSYS/端口错误直接同命令受控重跑，独立build/pytest-seals-evidenced临时目录。重算台账并如实列路由接入与完整玩法/暂挂分支区别。仅提交所属源/测试，报告 outputs/codex-seals-evidenced-report.md 含精确证据、红绿、测试、SHA和暂挂清单。主代理再独立评审和原UI验收。
