# 第 2 期丰盈仓廪离线实施验证

进入原首页设置，打开「账号」，点击「本地历史模式 · 丰盈仓廪」行的「进入」。入口打开原丰盈仓廪主窗，显示本地历史模式提示，原账号菜单继续由原窗口提供。范围为绮趣丰盈祭第 2 期，活动 70060502、分期 70440002、游戏 70441002。进入不写档。历史数据上下文仅供本期原窗口和它们发起的原消息使用。退出后原当前活动、分期配置及小游戏缓存仍由原模块提供。其余期及第 2 期活动副本属独立交付项。[原契约](codex-historical-minigame-contracts.md) [历史入口和原窗口接入](../patches/lua/OfflineHistoricalMini2UI.lua)

## 证据与实现

| 冻结证据 | 本地行为 |
| --- | --- |
| 原 `Activity2_MiniGameController` 生成 1–5 级作物，碰撞时做同级合成，由终止线自然结束。原局窗按照分期配置得出屏幕积分。在下一作物出现后，原计时变量可以为 0。 | 沿原窗口和控制器运行。私有桥从该原局实际合成与自然结束回调核验分值和提交时机。分值权重为 0、1、3、6、10、15、21、28、36、45、55。原提交窗继续发送空 `counts`、`stamp=0`、原 `point` 及原 `playSec`，凭据只保存在 Lua 内存。独立开局即使同分、同为 0 秒仍分别计数。同一局换序号重发复用其落盘收据。 |
| 10810 协议明确区分小游戏累积积分、每日累积积分、最高分和当日次数；原任务窗显示次数 `min(miniDailyNum, 2)/2`，两份冻结配置同为 2；原主窗 20523 文案为「今日收获1次」。 | 每次已证正分自然局新增一条记录、累计和当日积分各加本局分、独立累积完成量加一、最高分取最大。首次自然收获将日奖标为可领。该分数计算依赖原合成与权重，累计字段按协议说明更新。原配置分数字段 999999 的服务端限制仍待精确确认，原局积分和累计字段被检查为协议 int32 可表达值。 |
| 10812 返回 `DropTuple`、`miniDailyStat`、`gameId`。`game_day_reward` 为 `1:21001002:100`。 | 当次可领状态发丰收麦穗 ×100，领取与道具落在同一事务。原 Service 负责奖励窗和重读。 |
| 70460201–70460212 的原 `task_condition=267`，参数为完成次数 1–12、活动、游戏，开放条件 `70020100:1` 表示等级至少 1。共享请求 10804 携带活动 ID 和 int64 任务 UID。 | 原任务窗显示实际完成进度，满足原门槛后发 21010102 ×10 和 21001002 ×300。仅本活动、该槽映射的任务 UID 进入小游戏分支。活动任务原消费者更新本地模式的任务及奖励窗口；其余 10804 路由保留原分发。 |

源码依据见冻结 [BaseActivity](game-source-134405/BaseActivity.lua#L1953)、[BaseActivityStageConfig](game-source-134405/BaseActivityStageConfig.lua#L184)、[BaseActivityStageGame](game-source-134405/BaseActivityStageGame.lua#L34)、[BaseTask](game-source-134405/BaseTask.lua#L16913)、[主窗](game-source-134405/Activity2MiniGameMainWindow.lua#L8)、[任务窗](game-source-134405/Activity2MiniGameTaskWindow.lua#L85)、[原控制器](game-source-134405/Activity2_MiniGameController.lua#L267)、[原结算窗](game-source-134405/Activity2MiniGameSubmitWindow.lua#L32) 和 [协议](../build/protocol-current.proto#L174)。

### 本地身份和事务

- 保留原 Profile 容器和事务核心。新记录放在当前存档槽的活动及游戏账本，须由原局结束触发一次结算。获准变更把局记录、进度、领取位、库存及回执合并到同一 `settle_once`。局 ID 由本地事务会话和原局启动序号组成。已保存的成功回执在同业务身份、同序号下优先。领取位和局收据约束换序号的重发。
- taskUid 是按槽、活动、游戏和任务档位生成的本地正 int64，用于原客户端列表和领取。奖励 `DropTuple` 用现有背包模块明确映射物品 UID 和实际发放数量。奖励提示、库存缓存和广播通过现有客户端兼容接口消费。官方 UID 算法及实际服务端库存通知拆分待补证。
- 共享 110810/110811/110812 分发只让参与的原监听器消费该期响应。10804 原任务回复只在本期发送时写该期任务。关闭模式后，迟到响应释放原等待器并停止投递。其他期的监听、活动缓存和路由依旧独立。

### 待证分支

- 第三局到达到日显示上限后的玩法、最高分更新和记录规则尚待原服依据。当前按两次已证正分自然局开放，达到两次后可返回原主窗。零分及确认提前退出提示暂挂并可返回，取消退出继续原局。历史记录保留上限尚待证，已提交记录保留。
- 官方跨日语义尚待原服依据。已有离线通用日界只作保守停写标记，已提交数据原样读取，跨标记的开局、积分写入及发奖暂挂。该标记不建立丰盈仓廪的官方日界。其余历史活动和其他任务条件均保持各自待证状态。[缺证登记](../docs/original-rule-gap-register.md)

## 检验

- RED 在基线的原设置窗口得出 3 个账号项目，预期第 4 项本地历史入口，定向测试失败。首次普通沙箱执行报 WinError 623，受控重跑解决 Lua 进程权限边界。另修正了宿主装配继承的探索模拟夹具，随后取得业务 RED。
- GREEN 定向 5 项，覆盖原设置进入、两局同分同计时、相同及不同请求序号重发、未开局或伪造请求、原记录窗、日奖和任务原按钮、重复领取、写盘失败、零分和退出、跨标记停写、迟到回包和跨槽冷启。对照磁盘 `profile.json` 和 `profile.json.bak`，并经实际 `OfflineProfile`、原 `Net`、`MsgWaiter`、`ActorData` 和原活动 Service 验证。
- 宿主替身提供原生界面控件、镜头、World 接触输入和 pb 编解码，原 Lua 控制器处理合成与终止，原窗口消费服务端兼容字段。APK 实机触达、原物理接触、原生编解码、中文文案宽度和资源加载由根后续独立验收。
- 聚焦 **112 项通过，20.58 秒**。最终完整标准 **345 项通过，86.92 秒**，基线至提交的 `git diff --check` 通过。覆盖台账包含 296 个实际请求，103 项本地、18 项有未实现分支、3 项禁用、172 项未实现。新接入的 4 条共享请求均为本期部分覆盖。[覆盖台账](rpc-coverage.json)

```powershell
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py --basetemp=build/pytest-historical-mini2-red -x
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py --basetemp=build/pytest-historical-mini2-green -x
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_bag_lua.py tests/test_rpc_coverage.py --basetemp=build/pytest-historical-mini2-focused-final
python -B -m pytest -q --tb=short --basetemp=build/pytest-historical-mini2-full
```

Lua 5.4.8，Python 3.13.5。初始基线 `6345078b6158f973328ab0caf1d2894d8b7f9618`，首个候选 `074dcd05335117cc04f9820e304e9466f3e3bdc3`。报告和覆盖台账按仓库惯例保存在本地 outputs。

## 复审修正

- 原全局 Service 与历史窗口可能同时发送 70060502 / 70441002。首个候选只比对模式和两个 ID，导致普通活动请求读取或消费历史权益。修正后只有参与的原窗口及其专属原发送路径签发本地请求归属。标记绑定原请求表、消息名、业务身份和当时的窗口代际，保留原业务字段。原监听器的后续刷新单独使用该次投递上下文。当前原活动即使 ID 相同仍由原路由处理。旧窗口的点击和迟到回包均无法进入新打开的历史窗口。
- 首个候选在验证结算窗锚点前已经更改原局闭包，依赖恢复后仍不能重进。修正后先准备和验证全部原模块接口，再成组安装，应用异常时逆序恢复。专项分别注入结算窗缺少 `_ENV` 和应用过程中抛错，恢复后在同一进程进入并跑通原局结算。
- 独立回归覆盖原全局小游戏读、日奖、共享 10804 及奖励弹窗回调内发起的原全局请求。以上请求无法读取或消费历史记录。历史窗口合法领奖仍成功。原 10804 普通回包仍更新当前活动缓存，并投递普通监听器。复审补登记了配置的两个 999999 积分字段的原服用途及边界规则。 [首个候选独立复审](codex-historical-mini2-review.md) [缺证登记](../docs/original-rule-gap-register.md)

```powershell
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py -k 'ordinary-route or install-retry' --tb=short --basetemp=build/pytest-historical-mini2-review-red
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py --tb=short --basetemp=build/pytest-historical-mini2-review-neighbors
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_bag_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-historical-mini2-review-focused
python -B -m pytest -q --tb=short --basetemp=build/pytest-historical-mini2-review-full
```

RED 两项均失败，分别报「普通同期请求串入历史账本」和「恢复原锚点后同一进程仍不能重进」。修正后的专项 **7 项通过，3.92 秒**，聚焦 **114 项通过，24.15 秒**，完整标准 **347 项通过，88.47 秒**。复审修正提交 `d463bb418d2a978518b1248c13f1268dd67ab18e`，与首个候选的 `git diff --check` 通过。APK 设备验证仍待实施。

## 持续撤销故障修正

针对独立二审的剩余 P3，回归让安装与撤销向同一 `StartGame` 锚点写入时持续抛错。RED 显示入口只记录了撤销异常，已经替换的原服务刷新函数仍留在模块中，停止故障后无法重新进入。修正后，每项逆序撤销独立执行并记录异常，随后继续恢复较早挂钩。入口失败日志保留触发回滚的原应用错误和各撤销错误。用同一故障验证原主窗 `OnInit` 与 Service 环境确实还原、原 `StartGame` 保持原函数、日志保留两处错误，停止故障后同进程重新进入并走通一次普通原局结算。

```powershell
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py -k install-retry --tb=short --basetemp=build/pytest-historical-mini2-undo-red
python -B -m pytest -q tests/test_offline_historical_mini2_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py --tb=short --basetemp=build/pytest-historical-mini2-undo-green
```

RED 1 项按预期失败，包含 7 个小游戏场景、加载器和 Bootstrap 的聚焦测试 **82 项通过，18.90 秒**。恢复变更只涉及挂钩撤销和相关宿主测试，全量结果沿用上一候选记录。本次提交 `cce03e862450e1a5267eb1a49a83af591d819fc3`，相对 `d463bb4` 的 `git diff --check` 通过。
