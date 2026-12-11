# 徽章成长规则核对与暂挂

基线为 `4d8bb436881488d20abf4db52ac2b15f0e908cbc`。覆盖台账记录 296 项客户端请求，其中 115 项已路由，107 项完整、7 项部分支持、1 项有证据禁用。`LevelupBadgeReq` 为部分支持，穿戴、卸下与锁定仍为完整。 [覆盖台账](codex-rpc-coverage-current.json)

## 原版证据与处理

- 原升级按钮提交徽章 UID 和材料数量映射。预览依次查看每个到达等级的 `vice_type`，文案 1254 指定随机新增，1253 指定随机提升。三星 `21080231` 使用 `40004003`，模型第 2 级 `vice_type=1`，第 4 级为 `2`，第 3 级为 `0`。材料能一次跨过多个节点。`vice_attribute` 给出候选 ID 和配置数值，抽取时如何解释这组数值、如何处理候选和新增属性初始等级，以及随机强化如何选择既有属性仍待原服证据。整笔请求在首个遇到的待证节点返回明确暂挂提示。 [原请求](game-source-134405/BadgeWindow.lua#L811) · [预览](game-source-134405/BadgeWindow.lua#L1048) · [文案](game-source-134405/BaseWord_cn.lua#L3002) · [成长模型](game-source-134405/BaseBadgeLevelUp.lua#L98) · [徽章表](game-source-134405/BaseBadge.lua#L1313)
- 等值另行暂挂。初段预览用 `tatalExp > 0`，后续段用 `tatalExp > next_exp`，旧离线结算达到门槛即跨级，实际原服等值结果待核对。保持确定性增长路径。真实三星夹具从 0 级投入 300 经验后仍在 0 级，投入 400 经验后升到 1 级且余 40 经验。已穿戴徽章在跨级时刷新主属性及卡的派生属性，同等级经验增加时沿用已有卡属性。原响应消费者通过 `ActorData.UpdateOneBadgeData` 与 `ActorData.AddCard` 写入缓存，并发送原 `LV_UP` 窗口消息。 [原等值比较](game-source-134405/BadgeWindow.lua#L1055) · [原消费者](game-source-134405/BadgeService.lua#L86) · [实现](../patches/lua/OfflineBadges.lua#L557)
- 在 `settle_once` 中先复用已持久化回执，再于新请求的草稿验证材料、金币和每次等级跃迁。待证分支在扣费之前以元数据中止草稿，Bootstrap 转成 `-1000` 和原因提示。材料不足仍走 `-1`。徽章升级请求跳过 Bootstrap 的独立体力同步，穿戴等其他请求沿用各自现有路径。旧回执按原会话和序号返回，包含已有随机副属性的回执也可在新建存档读取实例中恢复。 [事务](../patches/lua/OfflineBadges.lua#L557) · [Bootstrap](../patches/lua/OfflineBootstrap.lua#L681)

## 验证

- RED 使用 `python -m pytest -q tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py -k 'badge_evidence_boundary or real_sources_generate_current_ledger' --tb=short --basetemp=build/pytest-badge-evidence-boundary`。普通沙箱拒绝启动 Lua 5.4 子进程，返回 `WinError 623`，同命令受控提权运行。真实用例返回 `10 failed, 23 deselected in 4.83s`。升 2 级旧逻辑添加首个未有候选 `40005501`，金币 5000→4400，经验材料堆 3→2。升 4 级旧逻辑把既有首条 `40005503` 强化 1→2，金币 5000→4000，另一材料堆 3→2。两笔都得到成功回包及磁盘变更，预期代码为 `-1000`。多级请求旧逻辑最终到第 3 级并在第 2 级擅定新增项。恰等门槛和跨一级后恰等下一个门槛均错误提交。材料不足仍有独立体力写档，旧序号在读回执前被空载荷拒绝。台账把该请求误计为 `implemented_local`。
- GREEN 聚焦 `python -m pytest -q tests/test_offline_badges_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-badge-evidence-boundary`，`34 passed in 4.08s`。九组真实配置集成覆盖随机新增、随机强化、越过中间随机行、两处等值、同级经验、确定性增长、材料不足与旧回执。经原 `BadgeService`、`ActorData`、`CardData`、`BadgeData` 消费。使用真实 `OfflineEnergy` 及已到期的恢复时间验证前置写档已隔离。重开 `OfflineProfile` 检查实际磁盘主档、备份、独立槽位字节、revision、金币与材料、徽章和卡、同步键、回执、窗口消息与红点。较早的合成夹具保留穿戴、卸下、锁定、64 位 UID 和跨会话幂等覆盖。
- 全量 `python -m pytest -q --basetemp=build/pytest-badge-evidence-boundary`，`247 passed in 62.24s`。

## 交付与自审

- 更改 `patches/lua/OfflineBadges.lua`、`patches/lua/OfflineBootstrap.lua`、`tools/rpc_coverage.py`，以及 `tests/lua/offline_badge_evidence_boundary_test.lua`、`tests/lua/offline_badges_test.lua`、`tests/lua/offline_bootstrap_test.lua`、`tests/test_offline_bootstrap_lua.py`、`tests/test_rpc_coverage.py`。按相同版本协议、脚本与已注册模块重新生成当前台账。范围检查及 `git diff HEAD^ HEAD --check` 通过。提交 `6be876c890e416686bf5dc4ee67a1d4d730477b4` 沿用基线提交的本地作者身份 `Codex <codex@local.invalid>`。
- 自审逐条检查了成长跨度、资格校验、回执顺序和暂挂返回。主机路由测试执行原 Lua 消费者，测试传输层沿用已存在的 Lua 消息替身。原生 protobuf 与原 UI 设备验收另行进行。此次验收仅写入 pytest 临时档与报告，实际设备、原资源、私档与 `STATE.md` 由各自任务维护。
