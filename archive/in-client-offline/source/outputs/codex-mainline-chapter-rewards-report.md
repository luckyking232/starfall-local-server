# 主线章节奖励事务实现报告

## 协议和原版依据

- `FetchSceneChapterRewardReq` 是 1506，请求为 `sceneType`、`chapterId`，均为 `int32`。响应 101506 为 `sceneType`、`rewardedChapter` 和 `repeated ItemTuple rewards`。元组 `tupleType`、`itemId`、`count` 为 `int32`，`uid` 为 `int64`。[请求及响应](../build/protocol-current.proto#L8025) · [消息编号](../build/protocol-current.proto#L2316) · [元组](../build/protocol-current.proto#L3873)
- 原窗口按 `AdventureMgr.GetNextRewardedChapter` 选择按 ID 排序的下一个主线章节，以配置的 `chapter_reward_stage` 判断资格。原 `AdventureData.IsStagePassed` 在主线中读取 `currentChapter/currentStage`。本地验证章节及关卡配置的场景归属后采用同一判断，支持已迈入下一章的旧档及 `currentStage=0` 的全通状态。[原窗口](game-source-134405/PlotRewardWindow.lua#L19) · [章节顺序](game-source-134405/AdventureMgr.lua#L100) · [主线通关判断](game-source-134405/AdventureData.lua#L169) · [终场标记协议](../build/protocol-current.proto#L7968)
- 第一章 `50000101` 要求通过 `50110109`。章节奖按原配置顺序发 `21000001 × 500`、`21000003 × 20000`、`21010001 × 10000`。真实 `OfflineBattle` 通关测试先验证另行结算的章末首通，再验证章奖余额增量和下一章 `50110201` 的状态。全 25 章逐项比对 `BaseChapter` 中的完整元组。[第一章](game-source-134405/BaseChapter.lua#L2) · [章末关卡](game-source-134405/BaseStage.lua#L337)
- 原 `AdventureService` 通过 `AdventureData.SaveRewardedChapter` 更新领奖标记并调用 `GetItemTips.Show`。主机集成测试使用原 `AdventureService`、`AdventureData`、`GetItemTips` 和 `ActorData`，覆盖回包前库存同步、归档场景原始响应、实际领奖回包和冷启动查询。[领奖消费者](game-source-134405/AdventureService.lua#L33) · [客户端领奖标记](game-source-134405/AdventureData.lua#L107) · [奖励展示](game-source-134405/GetItemTips.lua#L3)

## 事务和覆盖范围

- `chapterReward:FetchSceneChapterRewardReq:<session>:<sequence>` 由 Lua 整数会话和 `uint32` 序号规范化生成。`OfflineProfile.settle_once` 先读既有回执，再评价当前资格，并一次写入永久物品库存、`scene.rewardedChapter`、`itemsDirty/sceneDirty` 和回执。同序号跨存档对象读取旧结果。新序号重复领取被拒绝，不同槽位独立。[事务模块](../patches/lua/OfflineChapterRewards.lua) · [存档事务](../patches/lua/OfflineProfile.lua#L247)
- 复用已验收背包的永久物品校验、归属、叠堆及 UID 分配。失败、外来、过期及限期堆、UID 已占用及耗尽、64 位持久化、单项 `int32` 溢出均有测试。失败用例核对写次数、原始档案字节和修订号，Bootstrap 另行核查失败时的体力同步次数及具体错误提示。
- 仅主线场景 1 已接入。塔、资源本及其它场景经 `_offlineDisabledReason` 返回 `-1000`。实体奖励、限期到期戳以及章节体力及账号经验奖品缺本支路证据，遇到时拒绝全部发放。普通战斗掉落、扫荡及服务端的错误码优先级暂挂。台账把该请求列为 `implemented_partial`，未注册模块不计入已接入。[覆盖台账](codex-rpc-coverage-current.json#L1008)

## 测试结果

- RED 单元与路由台账。执行 `python -m pytest -q tests/test_offline_chapter_rewards_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_loader_lua.py tests/test_rpc_coverage.py -k 'chapter_reward or external_loader' --basetemp=build/pytest-chapter-rewards`。普通沙箱 Lua 子进程发出 `WinError 623`，同命令在受控权限重跑得到 `13 failed, 1 passed`。章奖事务用例缺模块，外部加载器落入回退，台账把未合并的模块错计为 `implemented_local`。
- RED 原客户端集成。执行 `python -m pytest -q 'tests/test_offline_bootstrap_lua.py::test_offline_item_delivery[chapter-reward-consumers]' --tb=short --basetemp=build/pytest-chapter-rewards`，确认路由未实现 `FetchSceneChapterRewardReq`，缓存余额仍为 `340`，预期为 `840`。
- GREEN 聚焦。执行 `python -m pytest -q tests/test_offline_chapter_rewards_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_loader_lua.py tests/test_offline_bag_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-chapter-rewards`，`49 passed in 5.06s`。中间一次失败定位至两次 `export_text()` 重编码的 JSON 键顺序，改为断言真实存储字节及写入计数。
- 全量。执行 `python -m pytest -q --basetemp=build/pytest-chapter-rewards`，`236 passed in 70.89s`。

## 变更与自审

- 实现 `patches/lua/OfflineChapterRewards.lua`，复用 `OfflineBag.lua` 的两个纯库存函数。`patches/offline.lua` 和 `OfflineBootstrap.lua` 注册模块，并让该事务独占写入及时间处理。
- 测试覆盖独立章节模块、外部加载、原客户端监听和领取后冷读取。`tools/rpc_coverage.py` 与覆盖用例登记实际路由，重新生成的 JSON 有 296 项客户端请求，115 项已路由，其中 6 项 partial。
- 自审对照：旧回执在配置、当前进度及钟表前读取，后续新序号照常受校验；失败拒绝不会留下回执。章奖使用主线场景游标及原配置，规避含失败和霜冻记录的公共关卡索引。归档只保留场景快照读取语义，脏标记使新领取状态在冷启动后仍可查询。
- 主机回包测试的 protobuf 编解码为桩，以确认路由、字段形状和消费链。原生 `pb` 与真实客户端设备链交由独立验收。
- 基线 `ae95c8b1cbe98774f0325e7f05c2ebc50485b06b`，提交 `f82a4ffd98b2b559a26102e8223bbd079e25e7d7`（`Implement offline mainline chapter rewards`）。使用该分支既有的 Codex 提交身份，通过单次 Git 参数提供。

## 独立评审修复

- 通用战斗曾在缺备战记录时按请求的 `sceneType` 写入进度。资源本末关 `50130105` 的原 `chapter_type=11`，错误报作主线场景 `1` 时会把主线 `currentStage` 写成 `0`，再发放第一章奖励。通用结算现在先在事务中核对关卡归属，再写关卡、场景、奖励和回执。通用备战同样核对归属，再分配序号、扣费和保存备战。现有战斗结果和备战缓存仍先用于重放。[资源本原配置](game-source-134405/BaseStage.lua#L21031) · [原备战场景来源](game-source-134405/FormationMgr.lua#L14) · [场景校验](../patches/lua/OfflineBattle.lua#L126)
- 跨场景用例在同一真实 `OfflineProfile` 实例先请求未通关章奖，再结算错误战斗，最后重试章奖。修复后核实主档字节、修订号及写次数均一致，章领奖仍返回未通关。独立用例覆盖与场景校验冲突的旧成功回执，确保重启后仍原样重放。原有终章 `currentStage=0` 用例继续验证合法旧档。备战检查 25 点体力零扣减且无备战记录、无新增序号。背包保留超限时的「请分批使用」诊断。
- RED。执行 `python -m pytest -q 'tests/test_offline_chapter_rewards_lua.py::test_offline_chapter_reward_transactions[foreign-battle]' 'tests/test_offline_chapter_rewards_lua.py::test_offline_chapter_reward_transactions[legacy-battle-replay]' tests/test_offline_battle_general_lua.py 'tests/test_offline_bag_lua.py::test_offline_bag_transactions[protocol-range]' --tb=short --basetemp=build/pytest-chapter-rewards-review`，`3 failed, 1 passed in 1.20s`。错误战斗输出 `foreign battle was accepted: mainline cursor=0, claimed chapter=50000101`。背包缺原超限提示。直接执行 `& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' tests/lua/offline_battle_general_test.lua '<WORKSPACE>/starfall-offline' '<WORKSPACE>/starfall-offline/outputs/game-source-134405' 'E:/134340933651834334/dist/StarfallBattleSolver_Fio_20261031/solver/runtime'`，录得错场景备战预期拒绝、实际成功。
- GREEN 聚焦。执行 `python -m pytest -q tests/test_offline_chapter_rewards_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_battle_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_bag_lua.py tests/test_offline_frost_lua.py tests/test_offline_expedition_lua.py --tb=short --basetemp=build/pytest-chapter-rewards-review`，`37 passed in 8.23s`。
- 全量。执行 `python -m pytest -q --basetemp=build/pytest-chapter-rewards-review`，`238 passed in 75.74s`。
- 变更为 `OfflineBattle.lua`、`OfflineBag.lua` 和对应战斗、章节奖、背包测试。自审核对过通用备战与结算的校验顺序、旧回执、合法终章和专用场景回归。修复提交 `4d8bb436881488d20abf4db52ac2b15f0e908cbc`（`Reject offline battle requests with mismatched scenes`）。
