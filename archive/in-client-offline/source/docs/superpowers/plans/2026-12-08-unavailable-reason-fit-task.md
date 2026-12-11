# 原警告框内完整显示暂挂原因

工程<WORKSPACE>/starfall-offline，基线b68ed3a8554c1db20a7870f23816e9434968786b（273标准测试、单份已有角色转换已独立Approved）。用户要求缺证分支明确暂挂，原UI/素材/交互保持。原设备6be876c已实际拒绝徽章随机强化且整档不变，但长原因在原FloatTips组件内裁切：稳定采样text框665×31、其遮罩父容器448×44、alpha1，完整句“徽章升级会随机强化副属性，原服抽选方式仍待核对，本次暂挂”不能全部看到。原截图 outputs/device-codex-badge-warning-stable-sample.png；实际几何日志在outputs/offline-bag-device-report.txt（主代理会再同步最新行），只读探针 build/codex-resume-20261208/read-warning-geometry.lua。原FloatTipsUtil.lua:62及原Message_FloatTipsUnit/FloatTipsByName为代码入口。不能把自适应Text的宽度等于textWidth误当无裁切，须考虑其448宽父容器。

这是既有拒绝理由的文案修复，不改规则、UI资产/布局/字体/全局Net、警告时序或经济事务。请先核对所有已实施证据边界的_offlineDisabledReason源串，限定OfflineSeals/OfflineBadges/OfflineBag/OfflineChapterRewards中真正用户可见的暂挂理由。原事务断言内部错误、原配置文案和其它系统不扩散。

- [ ] 将长暂挂理由缩为原框能完整容纳的具体中文短句。优先18个汉字等宽以内（448逻辑宽，现原字约21宽），可用简短ASCII数字；这是布局安全目标，不是人为的原服规则。保留具体对象、缺什么证据/尚待验收以及暂挂含义，不能统一成“暂不可用”。例如随机新增/随机强化分别说明缺原服规则，首大印章成长说明首次规则缺证，缺掉落池说明缺分配表，出售说明缺单价，经验恰等门槛说明边界缺证。最关键的区分词、掉落池/随机新增/随机强化/出售单价/请分批使用等现有回归语义保持。
- [ ] 详细依据继续以docs/original-rule-gap-register.md及专项报告保留；不把短句写成新允许规则，不改变-1000/独立errorCallback，不转成功、不改变partial/disabled分类，不增加点击确认/模态窗口，不把其它警告过滤掉。已知不缺证而仅未实现应准确写“待实现/待验收”，不假称原资料缺失。
- [ ] 纯文案且可逆，无需新增镜像字面量测试；运行现有Seals/Bag/Badge/Chapter/Bootstrap相关聚焦测试，修正由措辞变化确有必要的“语义片段”匹配，不能放松零写/消费者断言。完整标准测试、自审、diff --check后仅提交本任务源串及必要测试。不得改STATE/根台账/设备/私有档/原资源/概率；主代理会在不可变包上用原按钮再量textWidth<=父容器并截图。

报告 outputs/codex-unavailable-reason-fit-report.md，列每处缩写、语义依据与仍需设备确认的宽度边界，给出聚焦/完整结果和提交；短答状态/SHA/测试/报告，等待独立复审。
