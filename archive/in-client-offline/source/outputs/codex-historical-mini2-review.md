# 第 2 期丰盈仓廪独立复审

候选 `074dcd05335117cc04f9820e304e9466f3e3bdc3`，基线 `6345078b6158f973328ab0caf1d2894d8b7f9618`。覆盖本地历史模式的第 2 期小游戏及其普通分支。建议修复一项 P2 后再批准该候选。复审使用冻结源码、候选固定差异和独立宿主探针。

## 规格复审

### P2 普通活动请求可以领取本地历史日奖

`ui.capture` 用历史窗是否打开及活动和游戏 ID 判定请求归属。原当前活动视图和历史视图可以同时指向第 2 期的同一对 ID。此时未经历史窗口包装的原 Service 调用也会获得历史上下文。`buildResponse` 据此读写历史账本，成功后按历史消息分发。该行为违反历史上下文只供本期原历史窗口及其请求使用的要求。 [历史上下文捕获](../patches/lua/OfflineHistoricalMini2UI.lua#L301) [Bootstrap 请求捕获](../patches/lua/OfflineBootstrap.lua#L902) [日奖事务](../patches/lua/OfflineHistoricalMini2.lua#L226)

复现使用独立临时档和原 Lua Service、Net、MsgWaiter。进入历史模式，通过原开局、合成与自然终止路径完成一次正分局。将原活动模块的当前活动 ID 设为 70060502，历史窗保持打开。调用全局原 `Activity2_MiniGameService.MiniGameInfoReq` 和 `MiniGameGetDailyRewardReq`。两个原回调均收到成功，历史档立即增加 21001002 ×100，主档字节变更。探针输出 `ORDINARY_INFO=true, ORDINARY_REWARD=true, TOKEN_COUNT=100, ORDINARY_PRIMARY_CHANGED=true`。原第 2 期活动副本窗也使用这个全局 Service 读取小游戏。建议用历史窗口的实际发送范围和窗口代际绑定请求，覆盖 10810、10811、10812 及历史任务 10804，保留普通活动路线。 [原小游戏 Service](game-source-134405/Activity2_MiniGameService.lua#L2) [原活动副本窗](game-source-134405/Activity2DungeonWindow.lua#L21)

### 已核对的行为

- 入口接在原账号菜单更新之后，宿主验证原 3 条菜单与新增第 4 条共存。新增项显示「本地历史模式」「丰盈仓廪」和「进入」，打开原小游戏主窗时弹出本地历史提示。 [菜单接入](../patches/lua/OfflineHistoricalMini2UI.lua#L271)
- 原控制器决定果实随机、物理接触、合成及 2 秒终止线逻辑，原局窗按配置计算并显示积分。桥接层从原局合成与自然结束回调核对提交分值及秒数。宿主由原控制器的 World 接触回调进入合成和自然结束，原结算窗发送空 `counts`、`stamp=0` 与 `playSec=0`。独立两局同分、同秒分别落盘，同一局换序号重送保持两份存档文件字节一致，通用未授权结算和变造积分被拒绝。 [原合成](game-source-134405/Activity2_MiniGameController.lua#L267) [原终止线](game-source-134405/Activity2_MiniGameController.lua#L380) [原积分](game-source-134405/Activity2MiniGameWindow.lua#L64) [局凭据与收据](../patches/lua/OfflineHistoricalMini2.lua#L186)
- 冻结协议区分累计积分、每日累计积分、最高分及每日局数。原界面按当日一次展示日奖，任务页显示至多两次。正常正分局分别更新记录、局数和上述分数字段。日奖 21001002 ×100 和条件 267 的任务奖 21010102 ×10、21001002 ×300 与领取位和收据同笔落盘。任务检查等级条件及实际完成次数。读档、非法结算、重复提交和暂挂分支保持体力时钟原状。 [小游戏协议](../build/protocol-current.proto#L174) [原任务窗口](game-source-134405/Activity2MiniGameTaskWindow.lua#L88) [任务配置](game-source-134405/BaseTask.lua#L16913) [事务和奖品映射](../patches/lua/OfflineHistoricalMini2.lua#L143)
- 第三次、零分、确认提前退出和跨既有标记的新写入均暂挂。取消退出可继续原局，旧记录、库存和领奖位保持。配置的 `game_score` 和 `game_day_score` 均为 999999，原报错文案提及单局上限。当前实现核对给定局结果及协议 int32 范围，具体单局和日累计上限的服务端处理仍需同版证据，建议将这一项并入缺证登记。 [冻结配置](game-source-134405/BaseActivityStageConfig.lua#L215) [原结算错误处理](game-source-134405/Activity2_MiniGameService.lua#L13) [现有缺证登记](../docs/original-rule-gap-register.md#L24)

## 质量复审

### P3 桥接初始化中途失败后，同一进程无法重新进入

`install` 逐个改写已加载模块的闭包和函数，在最后才标记成功。如果较晚的原接口检查失败，外层清除 `mode`，此前的函数替换留在模块中。下一次安装把已包装的 `StartGame` 重新当作原闭包查找 `OnCombine`，会再次失败。宿主探针仅在首轮入口调用时将结算窗 `InitBtn` 替换为没有 `_ENV` 的临时函数，首轮按预期提示不可用，恢复原函数后第二次仍打不开，输出 `ENTRY_RECOVERS_AFTER_RESTORING_ANCHOR=false`。建议在改写任何模块前收集并验证全部原接口，或在失败时回滚安装。触发条件是首次安装过程中出现晚到的接口或装载故障。 [初始化和闭包替换](../patches/lua/OfflineHistoricalMini2UI.lua#L149) [后续结算窗接入](../patches/lua/OfflineHistoricalMini2UI.lua#L229) [入口异常处理](../patches/lua/OfflineHistoricalMini2UI.lua#L271)

### 独立验证记录

- Lua 5.4.8 通过临时目录单独运行 `rounds`、`rewards`、`boundaries`、`rollback`、`isolation`，五项均退出 0。覆盖原窗操作及同分两局、主动取消续玩、零分退出和第三局暂挂、主备文件回滚、无成功奖窗、关闭后迟到 110810 丢弃、另一档隔离和同档冷启恢复。
- 独立共享 10804 探针增加同消息的第二监听器，历史回包只由原活动任务监听器消费，历史奖不改原活动任务缓存。直接向真实原 Net 分发普通任务成功回包时，原缓存与第二监听器正常更新，历史任务状态保持。三个共享小游戏回包的附加监听器由现有宿主五项检查。
- 独立字段探针通过实际 Lua 请求入口和测试编解码替身，验证显式 0 的 `extStat`、`subId`、`stamp`、`playSec`、积分型浮点 ID 和请求序号。`4294967295.0` 归一后可重放，同序号及换序号不改档。精确十进制字符串任务 UID 保持 int64 身份，转为有损浮点的 UID 被拒绝。跨槽域模块拒绝原槽任务 UID，外来 UID 不改主备档。日奖回包元组数量 100、UID 9007199254741000。任务奖数量 10、300，UID 分别为 9007199254741001 和叠加代币的 9007199254741000。
- 固定候选差异 `git diff --check` 退出 0。实现报告另记 112 项聚焦和 345 项全量。此次独立复审复跑上述五项和临时探针。Unity 界面、摄像机、物理接触输入和 pb 编解码由宿主替身提供。APK 菜单触达、真实物理、原生 protobuf 及文字布局留设备验收。 [宿主测试入口](../tests/test_offline_historical_mini2_lua.py#L9) [实现报告](codex-historical-mini2-report.md)

## 修复提交复审 d463bb4

固定范围 `074dcd05335117cc04f9820e304e9466f3e3bdc3..d463bb418d2a978518b1248c13f1268dd67ab18e`。独立复跑七项宿主测试全部退出 0，固定差异 `git diff --check` 退出 0。实现报告记录 114 项聚焦和 347 项全量。

### 规格 Approved

- 原 P2 已修复。原窗口调用专属发送路径时签发请求归属，关联原表引用、命令、活动 ID、游戏 ID、任务 UID 及历史窗代际。该发送期间主动清除环境内的请求归属，原成功监听器通过本次投递单独申请 10810 刷新。原全局 Service 即使使用相同 ID，或在历史奖窗回调里发包，仍无法消费历史账本。历史任务响应排除普通 10804 监听器，普通 10804 仍更新原活动缓存并投递其监听器。 [原发送路径](../patches/lua/OfflineHistoricalMini2UI.lua#L61) [原监听器刷新](../patches/lua/OfflineHistoricalMini2UI.lua#L174) [回包分发](../patches/lua/OfflineHistoricalMini2UI.lua#L419)
- 独立探针从原日奖按钮取得一次真实请求，在写盘失败后验证复制请求表、换消息名、换活动 ID 和换游戏 ID 均无法消费历史数据。恢复同一代际的原表及原字段后重发，成功领取一次。原任务窗曾发出的任务表在主窗关闭再打开后无法使用，新窗口重新发起原任务请求才能领取。规则边界登记已补充两个积分上限字段的待证处理。 [请求核验](../patches/lua/OfflineHistoricalMini2UI.lua#L397) [规则边界](../docs/original-rule-gap-register.md#L25)

### 质量仍有一项 P3

原 P3 的缺少锚点和应用过程中一次性抛错均已通过复跑。剩余问题在逆序回滚的容错。应用失败后，回滚直接调用每项 `undo()`。若写入某锚点持续抛错，第一项回滚就可能再次触发同一写入错误，并跳过之前已应用的模块修改。 [安装回滚循环](../patches/lua/OfflineHistoricalMini2UI.lua#L354)

独立探针只让 `debug.setupvalue` 对 `game.UpdateInfo` 的 `StartGame` 锚点持续抛错，其余修改正常。此次 `StartGame` 本身保持原函数，但更早安装的主窗口 `OnInit` 未恢复。移除故障后，同进程第二次进入仍失败。探针输出 `PROBE_PRECEDING_MAIN_HOOK_RESTORED=false`、`PROBE_FAILED_START_UNCHANGED=true`、`PROBE_ENTRY_RECOVERED_AFTER_FAULT_REMOVED=false`。建议逐项保护撤销操作，保证单项撤销异常后仍继续恢复更早的修改，并保留原应用异常及撤销失败的信息。 [宿主原回归](../tests/lua/offline_historical_mini2_test.lua#L277)

## 最终复审 cce03e8

固定范围 `d463bb418d2a978518b1248c13f1268dd67ab18e..cce03e862450e1a5267eb1a49a83af591d819fc3`。固定差异 `git diff --check` 退出 0。

### 规格 Approved

前次请求归属结论继续适用。此次差异只更改安装失败时的撤销流程及宿主用例。APK 入口、原生物理和原生 protobuf 留设备验收。

### 质量 Approved

原持续撤销故障已修复。独立使用 Lua 5.4.8 在临时档复跑 `install-retry`，退出 0。安装与撤销在同一 `StartGame` 锚点各抛错一次，日志保留 `persistent hook apply fault` 和第 17 步的 `persistent hook undo fault`。更早的主窗 `OnInit` 和原 Service 环境均恢复，`StartGame` 维持原函数。撤除注入后同一进程重新进入，原控制器自然局成功结算，输出 `HISTORICAL_MINI2_OK install-retry`。 [逐项撤销](../patches/lua/OfflineHistoricalMini2UI.lua#L359) [持续故障回归](../tests/lua/offline_historical_mini2_test.lua#L299)

实现者记录最终候选 82 项聚焦通过。347 项标准测试对应前一候选 `d463bb4`。 [实现报告](codex-historical-mini2-report.md)
