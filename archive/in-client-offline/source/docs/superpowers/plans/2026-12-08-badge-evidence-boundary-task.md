# 徽章成长的已证边界与暂挂

在 <WORKSPACE>/starfall-offline 继续既有原版规则兼容工作，基线4d8bb436881488d20abf4db52ac2b15f0e908cbc（238标准测试，章奖修复独立Approved）。用户最新要求：“保持原版要求，缺证据的分支暂挂，最后集中核对”。本任务纠正现有升级处理器在原版明确随机节点固定取首项的行为，保留有证的确定性成长。不得伪造随机结果或把候选列表当完整抽样规则。

先读 outputs/codex-implemented-rule-boundaries.md 第1节及 outputs/codex-entity-reward-contracts.md 徽章段，核对原 BadgeWindow.lua:811/1048、BaseWord_cn.lua:3002/3006、BaseBadgeLevelUp、BaseBadge、BadgeService，以及当前OfflineBadges.lua:408/641/674。用真实配置辨认vice_type=1/2节点、单笔可跨多级及原经验预览/结算边界，不能只在最终一级检查。

文件边界：OfflineBadges.lua、必要的OfflineBootstrap.lua接入、tools/rpc_coverage.py与徽章/接入/台账回归；最小修改，不重构其它模块，不改STATE/设备/私有档/原素材。主代理正在独立不可变9332ac6包做设备验收，不会改你的源码。遵循TDD、验证技能及SDD实现者契约。

- [ ] 先RED证明原有代码在真实三星徽章升2级新增、升4级强化时固定选首项，并以失败预期断言当前有消费/状态变化；随后确保触及vice_type1/2的整笔升级在扣材料/金币/改徽章或卡之前暂挂，具体解释缺少原服随机抽选及初始等级依据。不新增本地抽签、自定权重或默认新属性等级。
- [ ] 不涉及随机副属性变化、规则足够明确的当前等级经验增加或确定性等级成长继续按原表执行，主属性、已有卡属性与原响应消费者一致。精确到经验门槛时原UI严格大于与旧结算大于等于不一致，若本请求依赖这个待证差异决定是否升级，也按用户要求暂挂，并单列理由；不得自行宣称任一边界就是原服务端规则。
- [ ] 旧成功回执必须在当前预检之前恢复，即使旧版本已经产生包含随机属性的结果，也不重抽、不修改历史结果或重扣材料。当前合法既有徽章/旧档字段保留。新序号重试仍检查当下规则。失败/暂挂不新增回执，不推进同步键、不发布虚假卡/徽章成功通知。
- [ ] 暂挂沿用_offlineDisabledReason与-1000，原UI具体提示，不能普通return元数据后被settle_once当成功提交；Bootstrap在此处理器之前不得独立写体力时间。保持穿戴/卸下/锁定等现有确定请求行为。标记LevelupBadgeReq为partial，不把路由当完整成长已完成。
- [ ] TDD用真实OfflineProfile/原表与原BadgeService、ActorData或相关消费者：同等级安全经验增加、任一跨随机节点、一次跨多个等级、准确经验边界、材料不足、旧成功回执新实例重放、原有徽章字段/其它卡/不同槽位不变。断言暂挂前后真实文件字节、revision、材料金币、徽章/卡/回执及通知。原生protobuf和原UI设备测试仍由主代理另行验收，勿用identity桩冒充。
- [ ] 聚焦通过后完整标准测试，沙箱进程/端口权限失败同命令受控重跑，独立build/pytest-badge-evidence-boundary；只提交所属源和测试，不包含根STATE或其它未追踪文件。更新覆盖台账并记录所有仍待证的业务分支。

报告 outputs/codex-badge-evidence-boundary-report.md，写精确证据、RED/GREEN命令与输出、全量、文件、提交、自审及疑虑；最终仅返回状态、提交、一行测试与报告。完成后交独立规格和质量复审，不自动部署。
