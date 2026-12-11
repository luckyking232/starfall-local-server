# 原远征缺证边界实施报告

## 证据与当前入口

冻结版 `BaseExpedition` 引用 50002001–50002004 与 50002101–50002104。搜索同版 `BaseChapter`、`BaseStage` 及其分表，未找到这些章关或场景 6 配置。原地图表记录 101、102、103 对应地图 10408、10603、10803，队伍容量 4、6、8。波次数量与先后、怪物分配、轮换、星数判定及原服进度仍待证。已核对账号归档清单和设备种子文件名，未找到原服 `GetExpeditionInfoRsp` 或领奖回包，因而关闭原信息查询。原奖励表仅载名称、索引和星数门槛，原领奖消费者需要 `goods` 和 `rewards`。实际奖品缺证，领奖请求有独立提示。 [远征章节引用](game-source-134405/BaseExpedition.lua#L2) [地图与容量](game-source-134405/BaseExpeditionMap.lua#L2) [星级门槛](game-source-134405/BaseExpeditionReward.lua#L2) [原领奖消费者](game-source-134405/ExpeditionService.lua#L21)

基线 `b7d1459` 的 50900101–50900104、借用主线关卡、第二波更换怪物组和 30 日周期属于本地实验。历史双波样本的 50110102、seqId 5 和 10408／10603 地图仍可用于研究。原结算消费者会把首波回执的 `nextInitData` 用作下一波真实初始化，并消费末波结算。此次保留存档里的 `expedition`、`expeditionPrepare`、`expeditionRuns`、`expeditionResults`、历史备战、交易回执、物品和角色。场景 6 的所有结算，包括旧首波和末波请求，返回具体暂挂原因。旧回执无需重写，既有收益保留。 [基线实物与战报范围](codex-battle-record-contracts.md#可验收的原远征入口和持久化) [原换波消费者](game-source-134405/BattleService.lua#L158)

启动移除实验初始化和配置注入，连同旧编队与完赛判断包装。探索停止注入 76900001 和 75900001，停止发布旧驻地图标，原派遣 76201103 保留。冻结版 `BaseManorGoTo` 与 `BaseManorEvent` 均无类型 11 的对应探索入口配置。原窗口和请求消费者仍在，设备可以用受控原窗口触发或诊断定位并验证失败后可返回。正式探索地图里的自然远征入口同样待证。 [原探索菜单类别](game-source-134405/BaseManorGoTo.lua) [原服务调用](game-source-134405/ExpeditionWindow.lua#L62)

| 请求 | 覆盖状态 | 处理 |
| --- | --- | --- |
| GetExpeditionInfoReq | disabled_evidence | 原章关和轮换待核对，返回 -1000 |
| GetExpeditionRewardReq | disabled_evidence | 原奖品待核对，返回 -1000 |
| GetStagePrepareInfoReq | implemented_partial | 场景 6 先于 Bootstrap 外层能量同步暂挂，主线编队仍可读 |
| PrepareBattleReq | implemented_partial | 场景 6 先于备战回执、体力时钟及扣费暂挂 |
| ChallengeStageReq | implemented_partial | 场景 6 先于读取成功回执、时钟和结算暂挂 |

覆盖工具重算 296 个原请求。其中完整本地实现 103、部分 14、缺证暂挂 3（SaleItemReq 与两项远征请求；真实支付政策禁用另列）、未路由 176，总共 120 项已路由。此任务记录为原远征缺证暂挂，独立场景验证另计。 [缺证台账](../docs/original-rule-gap-register.md) [生成的覆盖台账](rpc-coverage.json)

## 回归

- RED。普通沙箱启动 Lua 5.4 触发 `WinError 623`，原命令受控重跑得 10 failed、1 passed。启动新建实验对象。信息、编队、备战和两个旧结算回真实成功。旧档冷启重造章节，形似原服但未经验证的档会在启动时报错。领奖只显示通用未实现。修齐待结算实验波的旧结构后再跑四项，得到 4 failed。存档底层写入单次编队 6 次、备战 18 次、新首波结算 12 次、旧首波回执重送 3 次。后两项调用原换波函数。覆盖 RED 证实仅绑定拒绝处理器会被旧台账误计为完整本地实现。
- GREEN。真实 `OfflineProfile` 经宿主文件适配器读写磁盘，新旧槽独立。用旧结构最小夹具覆盖初始、过期实验、冷启、未经证实的状态、首末波历史回执和仍在途首波。所有暂挂请求各发两次。在已过午夜且体力恢复到期时检查主档、备份和另槽四份文件逐字节、活动及新读实例 revision、写入计数和结算事务计数。未向原 TableData 注入 509… 章、波次地图或旧探索事件格。失败响应的成功正文为空，无 `nextInitData`、活动推进、成功物品通知、领奖窗和编队缓存写入。
- 正对照。场景 6 编队被拒后，同一原 `FormationService` 成功消费场景 1 编队。既有主线 50110102 真配置测试验证无掉落组时体力到期恢复 1 点、扣 5 点开战、固定首通奖励和重复战果；霜冻首场经原BattleMgr.InitBattle与headless_compat/solver_control进行宿主无界面Lua战斗并重读战果（未运行APK C#或原UI）；探索仍能经原消息解析派遣位置并正常派发和领取。
- 宿主边界。请求走原 `Net`、`MsgWaiter`、`FormationService`、`BattleService` 及 `ExpeditionService`，宿主 `pb.encode/decode` 仍用现有消息替身。原生 protobuf 字节和原警告浮层的像素宽度待设备验收。四条提示为 11、11、14、16 字符，最长低于仓库既有 18 字符约束。测试仅操作 pytest 临时槽位。

```powershell
python -B -m pytest -q tests/test_offline_expedition_lua.py --tb=short --basetemp=build/pytest-expedition-boundary/red
python -B -m pytest -q tests/test_rpc_coverage.py -k real_sources_generate_current_ledger --tb=short --basetemp=build/pytest-expedition-boundary/coverage-red
python -B -m pytest -q tests/test_offline_expedition_lua.py tests/test_offline_exploration_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_frost_lua.py tests/test_offline_dispatch_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-expedition-boundary/focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-expedition-boundary/full
```

聚焦 110 项通过，用时 23.28 秒。完整标准 340 项通过，用时 77.39 秒。收紧浮层长度和补齐旧备战最小夹具后，远征专测 11 项通过，用时 2.22 秒。Lua 回归均在受控权限下运行。

## 提交

基线 `b7d14598a1f17a0d89b6c0af12aa2652a2080cde`，候选 `e0c2af2f4228cf359b79a7c1f608dffbf5dc08f1`。11 个任务文件显式暂存并提交，候选差异通过 `git diff --check b7d1459 HEAD`。报告与生成的覆盖台账按仓库现有约定写入本地 outputs。独立规格和质量复审、不可变包设备验收待根任务执行。

## 原窗口拒绝后返回修复

设备固定包 `6345078` 中受控打开原 `ExpeditionWindow`。原 `GetExpeditionInfoRsp` 返回 `-1000`，原生封包 19 字节，档案保留 revision 595。窗口只显示黑底与部分控件，点击原返回位置后窗口仍开。原窗口在 `OnInit` 请求信息，成功回调才经 `InitWithData`、`UpdateInfo` 进入 `SetCurrencyReturn`，因此失败路径没有绑定返回操作。设备诊断手动调用原 `UIMgr:CloseWindow` 后，远征窗口从列表移除并自动恢复 Home。由受控入口观察到的结果限定于原窗口关闭路径。 [原窗口初始化](game-source-134405/ExpeditionWindow.lua#L62) [原返回绑定](game-source-134405/CurrencyReturnWindow.lua#L46)

仅远征信息的明确缺证响应带有投递后的界面处理。发起查询前记录前台远征窗口的原实例。原派发完成后再次核对此实例和前台状态，命中时调用原关闭方法，再显示「原远征章关和轮换待核对」。同名新实例、已关闭、查询时或返回时处于后台的窗口均保持当前状态。领奖仍只提示奖品缺证。没有调用原成功初始化；此流程沿用 `-1000`、零写及旧回执保留。原端设备诊断此前已检查信息、领奖、场景 6 编队与备战，以及旧 seqId 5 首末波结算，共六条失败回包，主档字节与 revision 595 保持相同，首波未换波。

- RED 从原 `ExpeditionWindow.OnInit` 经原 `ExpeditionService`、`Net` 和 `MsgWaiter` 发请求。原返回失败后关闭计数应为 1，实为 0。17 项中 1 失败、16 通过。
- GREEN 聚焦测试 115 项通过，用时 25.09 秒。新增六个宿主用例覆盖关闭与提示次序、同名新实例、响应前被遮挡、响应前已关闭、从后台发起的查询、领奖仅提示。原 Lua 调用层在宿主运行，原生窗口桥、组件树和上一层恢复由测试替身提供。主备档和另槽字节、revision、事务、成功消费者及短提示沿用原测试断言。新候选的原生自动关闭、恢复 Home 与提示像素宽度留待设备复验。

```powershell
python -B -m pytest -q tests/test_offline_expedition_lua.py --tb=short --basetemp=build/pytest-expedition-window/red
python -B -m pytest -q tests/test_offline_expedition_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_historical_mini2_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-expedition-window/focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-expedition-window/full
```

最终基线 `cce03e862450e1a5267eb1a49a83af591d819fc3`，完整标准测试 353 项通过，用时 89.97 秒。提交 `3186bcde61e94534013e032e43b2369051564631`，只包含 Bootstrap 和两份远征测试，`git diff --check cce03e8 HEAD` 通过。
