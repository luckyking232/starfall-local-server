# 本地账号资料与设置事务实施任务

> 执行原七阶段计划阶段 3，使用 subagent-driven-development、TDD、verification-before-completion。保持既有旧号模式与归档导入行为。

目标：把现有客户端账号资料/设置的本地操作从未实现路由变成真实、可持久化、可重放的存档事务。原 APK、界面、原资源与真实账号均不改。

工程：<WORKSPACE>/starfall-offline，分支 codex/full-offline-continuation。依赖 OfflineProfile.new_store/settle_once；刚完成的核心恢复提交为 35174f184bf9f3d59b8190596d78436504c80e67，已独立评审通过。主代理操作设备，你不得使用 ADB 或修改存档。

文件：新增 patches/lua/OfflineActor.lua、tests/lua/offline_actor_test.lua、tests/test_offline_actor_lua.py；修改 patches/offline.lua、patches/lua/OfflineBootstrap.lua、tools/rpc_coverage.py 及有必要的覆盖/启动测试。允许为此任务补充对应源码证据说明，不改其他业务模块、STATE、配置资源或私有档。

查证源：outputs/game-source-134405/ActorService.lua、ActorData.lua、PlayerWindow/设置/改名/生日相关窗口、BaseFixed.lua 与相关头像/时装/Guide 配置。多行原始协议已解码到 build/protocol-current.proto（不要 rg Proto.lua 的单行 Schema）。只取字段/规则事实，不复制窗口或资源。

接口：OfflineActor.new(store, session) 返回 actor.handlers。事务 key 为 actor:<request>:<session>:<head.sequence>，缓存首次结果；所有参数和拥有权校验在 mutator 中，失败不扣资源、不改 dirty/revision。Bootstrap 注册按现有其他领域模式；EnterGameReq 应读取持久 settings，现有归档 actor 及其它 dirty 边界保留。

- [ ] 逐项核对并实现 SaveSettingsReq、SetProfileDisplayCardsReq、SetProfileShowResourceReq、SetBirthdayReq、SetCardFashionShowReq、ChangeFaceReq、ChangeHeadReq、FinishGuideReq、SyncItemsReq，以及有完整本地配置证据时的 ChangeNameReq。每个消息必须符合原始字段/窗口消费者，不能凭名称猜协议。
- [ ] 资料字段仅改必要属性；展示卡/时装/头像必须校验实际拥有，重复/无效项回滚；生日只按原 UI/config 的语义修改；引导只持久完成的真实 id，不能全局跳过或偷偷解锁新档。
- [ ] Settings 保存完整序列化字符串及原 opType/value 契约，重启 EnterGameRsp 可恢复；SyncItemsReq 必须让原 ActorData.UpdateItem 正确消费当前物品/同步键，不能返回空响应冒充同步。
- [ ] 改名按原配置明确的次数/道具/金币/长度约束实施；如果客户端配置不足以证实成本或某个头像解锁判定，提交准确证据并单独留出该分支，不发假成功、不编造收费。
- [ ] 不处理 CreateActorReq（新档流程属后续阶段6B）、真人好友/资料、真实账号密码/验证码/兑换码服务。本任务不能把这些请求算完成。
- [ ] 每类新行为先失败测试、真正观察 RED，再实现；真实 OfflineProfile 内存文件系统测试覆盖重放、重启、两个独立槽位、失败回滚、64位卡UID、归档已有属性不丢失。额外使用原 ActorService/ActorData 消费器核验 settings/资料/物品回包。
- [ ] loader、Bootstrap、覆盖扫描全部接入，表明实际 handler 状态；重算 outputs/rpc-coverage.json，不将独立文件存在当接入。运行聚焦测试和完整标准测试，沙箱环境 Lua/MSYS/端口错误直接受控重跑。使用独立 build/pytest-local-actor basetemp。
- [ ] 自审，仅提交本任务所属文件，不将主代理文档/STATE 或忽略产物混入提交；报告 outputs/codex-local-actor-report.md 列 RED/GREEN、精确源码依据、路由统计、缺证据项、验证结果及提交SHA。设备原UI验收由主代理在报告后进行。

验收：资料/设置具有真实事务和恢复能力，原消息消费者可用，未实现分支如实保留。完成本任务不代表完整游戏、新玩家或社交系统完成。
