# 原版招募出卡暂挂验证

候选提交为 `a9e0258ab5e8dca0db5e0d7da96922cdf7602342`，基线为 `ea1fc88`。本次收口覆盖普通 `DoGachaReq`、池快照与历史记录的读取，以及旧成功回执的兼容。

## 实施

- 新 `DoGachaReq` 先按当前槽的原键 `gacha:DoGachaReq:<session>:<sequence>` 读取已有成功结果。匹配回执直接返回已保存的结果。原展示行存在时，卡池关闭、抽卡模式查不到或池模型缺失仍可恢复。同序号的新会话或另一槽走新请求逻辑。有效新模式在读取池模型、日界、费用、RNG 或发卡前直接暂挂。非法模式、请求或缺失序号保留失败响应。删除了旧生成路径及其 RNG 注入点，空结果无法作为成功回执。
- Bootstrap 对 `DoGachaReq`、`GetGachaInfoReq` 和 `GetGachaRecordsReq` 跳过独立体力时间同步。新抽卡保留原消息号 `110502` 和 sequence，经原错误流程返回 `-1000` 与“招募出卡分配待核对，暂挂”。旧成功重放只在运行时没有对应 UID 时触发现有 `CardUpdateNotify` 和时装缓存同步，再交给原招募成功消费者。重发由缓存 UID 与原等待器去重。
- 池信息保留原始归档优先级、dirty 本地值和合法空池。原概率页继续用原配置和公示文案，历史记录继续按原池或共享类型键读取。历史记录顺序、池号、时间、UID、旧模拟状态以及领到的卡、时装、物品和回执均由存档原样提供。

## RED

普通沙箱启动 Lua 5.4 返回 `WinError 623`。受控权限重跑相同命令后，第一组为 12 失败、1 通过、17 未选择。常驻、启程、特定、典藏、免费和补币测试比对了真实主档与备份。旧实现 revision 从 2 到 3、回执从 1 到 2，注入的 RNG 在各有效请求中调用 1 至 30 次。旧池模型缺失提前拦住既有回执，覆盖台账仍把新抽卡归为完整。只读记录模块本身通过。

第二组 8 项原消息链路用例全部失败。新抽卡从 revision 14 到 16，持久 RNG 从 31 到 33，回执从 1 到 2，并产生 `CardUpdateNotify`。七组未知模式、池与记录读取、旧回执重放均由外层独立落盘，从 revision 14 到 15。所有用例的预置体力已到恢复点且跨日，旧外层把体力从 5 加到 6，并把已购次数从 2 清为 0。

```powershell
python -B -m pytest -q tests/test_offline_gacha_lua.py tests/test_rpc_coverage.py -k 'offline_gacha_handlers or real_sources_generate_current_ledger' --tb=short --basetemp=build/pytest-gacha-boundary-red
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k gacha_evidence_wire --tb=short --basetemp=build/pytest-gacha-wire-red
```

## GREEN 与覆盖核对

初次实施的聚焦 Profile、JSON、Gacha、Bootstrap 和覆盖台账测试 81 项通过，用时 11.42 秒。完整标准测试 307 项通过，用时 83.78 秒。20 个招募用例覆盖四类池、单抽、十抽、免费、票券与补币、69/70 且有 UP 保证、配置模型不可用、非法请求、冷读旧回执、跨槽与会话、历史记录，以及实际原消息分发。提交前后的 diff 空白检查通过。

落盘测试调用真实 `OfflineProfile` 与 `OfflineEnergy`，比较实际磁盘主档、备份及冷读 revision、写调用、RNG、历史和事务回执。原 `Net.lua`、`MsgWaiter.lua`、`LotteryService.lua`、卡缓存及通知消费者在宿主运行。测试适配器按原 `Proto.Schema` 的字段号和类型编码及解码本次覆盖的 protobuf 字节，保留 int64 UID，核对了消息号、序号、响应码、拒绝空载荷和含未知字段的归档字节。Unity 视窗与演出接口由测试夹具观察。宿主结果的边界到原 Lua 消费者为止，APK 原生 pb、真实窗口提示稳定帧与触控由独立设备验收确认。

```powershell
python -B -m pytest -q tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_gacha_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-gacha-boundary-focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-gacha-boundary-full
git diff --check
git diff --check HEAD^ HEAD
```

| 原客户端请求 | 台账状态 | 当前行为 |
| --- | --- | --- |
| `DoGachaReq` | `implemented_partial` | 新结算暂挂，同槽同会话同序号旧成功结果可恢复 |
| `GetGachaInfoReq` | `implemented_local` | 只读快照 |
| `GetGachaRecordsReq` | `implemented_local` | 只读历史 |

实际请求 296，已路由 115，其中完整 104、部分 10、明确禁用 1，未实现 181。协议定义 325，原调用 296，协议独有 29，其中已实现 1。自审核对了三条招募请求在 Bootstrap 的前置时钟及成功后缓存分支、回执键与读取顺序、归档与 dirty 优先级、测试输入的池/模式对应和变更范围。 [覆盖台账](codex-rpc-coverage-current.json)

## 独立复审后的历史回执修正

独立复审发现，非空的 `drops` 仍可能包含缺少 `item` 的记录。沿原消息链复现 `drops={{}}` 后，`LotteryService` 第 48 行读取空 `item` 抛错。未知角色在第 79 行读取空角色配置，首张有效但后续掉落缺字段的夹具则在第 76 行抛错，期间旧路径已经发送一条卡通知。错误元组类型、零数量或零 UID 原先也得到成功返回。空掉落数组原先已返回 `-1000`，补测要求显示具体回执原因。最终 RED 为 7 失败、1 通过、49 未选择。通过的是有效的重复出卡转换回执。 [独立复审](codex-gacha-original-evidence-boundary-review.md) · [原招募消费者](game-source-134405/LotteryService.lua#L45)

现在先检查整组历史卡元组的类型、单卡数量、有效 UID、已配置角色及原演出需要的星级和类型，然后才进入成功响应。缺损回执以原 `110502`、原序号和 `-1000` 返回“历史招募回执不完整，暂不能回放”，主档和备份仍逐字节相同。有效回执按原值返回，重复转换仍保留原物品、数量与 UID。历史回执校验读取单卡展示配置，卡池开关、模式和抽样模型与回放资格无关。

修正后聚焦 89 项通过，用时 14.40 秒。完整标准测试 315 项通过，用时 87.41 秒。基线到最终候选的 diff 空白检查通过。复审修正提交只包含 `OfflineGacha.lua`、既有宿主招募用例和它的 pytest 参数。

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k 'replay-corrupt or replay-duplicate' --tb=short --basetemp=build/pytest-gacha-corrupt-red
python -B -m pytest -q tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_gacha_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-gacha-corrupt-focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-gacha-corrupt-full
git diff --check ea1fc88 HEAD
```

## 二审后的封包与演出修正

基于 `9f39424`，坏转换元组和无法编码的总次数映射都在已经发出 `401` 后中断，`110502` 未排队，原等待器没有收到答复。池号为 0 或指向不存在的展示行时，旧路径先发 `401` 和成功的 `110502`，随后原 `LotteryEffect.lua` 第 34 行读取空 `gachaConfig` 抛错。四个宿主反例均红灯。另一个有效的缺缓存用例证实原通知发出时响应正文和信封尚未编码。 [二审报告](codex-gacha-original-evidence-boundary-review.md) · [原演出展示行](game-source-134405/LotteryEffect.lua#L24)

旧回执现在要求演出使用的池号是正 int32，且存在带类型的原 `BaseGacha` 展示行。闭池、旧模式缺失、无隐藏档位模型的有效旧回执仍可读。普通转换元组按旧物品 ID 和数量通过校验，保留原 UID 或原协议的缺省 UID。测试还覆盖持久回执混入非法本地错误标记的处理。

`OfflineBootstrap` 在尝试更新任何运行时缓存前，先在受保护调用中编码整个 `DoGachaRsp` 正文和 `Msg` 信封，以及需要发出的卡通知。准备成功后复用已编码信封，原 `401` 消费仍早于 `110502`，每个回执只编一次响应正文与信封。准备失败走原消息号、序号和 `-1000` 错误响应，原等待器释放，主档与备份、卡和时装缓存逐项核对保持原值。宿主的编码失败证明来自有限 protobuf 字节适配器，非法展示行反例调用了原 `LotteryEffect`，Unity 实例化与着色由夹具替代。

修正后聚焦 95 项通过，用时 15.66 秒。完整标准测试 321 项通过，用时 87.51 秒。基线到最终候选的 diff 空白检查通过。

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k 'replay-corrupt-change-item or replay-corrupt-pool or replay-corrupt-response-map' --tb=short --basetemp=build/pytest-gacha-encoding-red
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k replay-new-cache --tb=short --basetemp=build/pytest-gacha-encoding-red
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k 'replay-duplicate-default-uid or replay-corrupt-control-field' --tb=short --basetemp=build/pytest-gacha-encoding-red
python -B -m pytest -q tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_gacha_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-gacha-encoding-focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-gacha-encoding-full
git diff --check ea1fc88 92590d190747cddef7fba85974a2d9a496191faa
```

## 三审后的掉落列表连续性修正

新增原消息链回归，使用真实 `OfflineProfile` 冷读确认索引 1 是有效卡、索引 2 为空、索引 3 仍保存损坏条目。基线 `92590d1` 只读取无空孔的前缀并成功返回，实际发出 `401` 和 `110502/retCode=0`，新增回归以 1 失败、63 未选择验证红灯。 [三审报告](codex-gacha-original-evidence-boundary-review.md)

卡掉落与普通转换现在使用同一个连续数组检查。检查逐个访问实际键，核对索引边界和数量，随后逐项校验元组。有空孔的回执整笔以 `-1000` 返回，等待器释放，主档、备份、库存、角色和时装缓存保持原值。连续数组中的有效旧回执与转换按原值恢复。

修正后聚焦 96 项通过，用时 17.39 秒。完整标准测试 322 项通过，用时 104.18 秒。基线到最终候选的 diff 空白检查通过。

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k replay-corrupt-sparse-drops --tb=short --basetemp=build/pytest-gacha-sparse-red
python -B -m pytest -q tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_gacha_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-gacha-sparse-focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-gacha-sparse-full
git diff --check ea1fc88 a9e0258ab5e8dca0db5e0d7da96922cdf7602342
```

## 待核对的原版规则

公示约束可证的范围包括对应池五星基础 2%、第 61 至 69 抽从 7% 到 47%、第 70 抽必得，以及明确标记星级的 UP 条件份额。完整出卡仍需 225… 档内权重、软保底非五星档的分配、四星与交叠保底转移，以及首次与重复招募的发卡、转换和通知样本。额外自选、兑换和活动招募属于独立协议，本次只覆盖上表。 [原版招募证据](codex-gacha-original-boundary-analysis.md) · [缺证登记](../docs/original-rule-gap-register.md)
