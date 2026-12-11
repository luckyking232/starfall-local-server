# 第 1 期花田采撷本地历史首局

基线 `9e200d75ac669bce219a5bad3ae0a9b1ba25a713`，实施提交 `f429957e164f3ebc6ce4dc634ecdf6799d326cf5`。 [原 134405 契约](codex-mini1-original-contracts.md) [实施计划](../docs/superpowers/plans/2026-12-08-historical-mini1-task.md)

## 原界面、对局和协议

设置新增「本地历史模式 · 花田采撷」。入口打开活动 `70060501`、分期 `70440001`（`show_id=1`）、小游戏 `70441001` 的原主窗。成功点花走原 `DeleteFlower`、原采花音效、积分动画和原计分。原倒计时关窗启动，原控制器继续使用 `Time.deltaTime` 和原随机位置、生成频率、消失动画、暂停、取消退出及超过 30 秒的自然结束。历史入口在原开始与结束回调、原窗和既有本地协议之间接入状态。 [第 1 期窗口接线](../patches/lua/OfflineHistoricalMini1UI.lua)

原按钮和原 Service 继续提供 `10810`、`10811`、`10812` 及 `10804`。原 `10811` 自然首局发 `records.counts/point/stamp=0` 和固定 `playSec=180`，`extStat` 保持默认。原提前退出按钮也算出同形字段，确认后保留原关闭流程，显示「退出结算待核对，未计入收获」。独立凭据仅存于内存，绑定完成原倒计时的当前游戏窗、原控制器的自然结束、原成功点击计数、原结束动画及原结算窗。原结算窗打开时分数仍待提交，原「结束采撷」与「再来一局」点击才提交原协议字段。原后续读包刷新主窗，原记录、日奖和任务页消费对应原字段。 [请求作用域和响应桥](../patches/lua/OfflineHistoricalMiniGameUI.lua)

## 首局账本与奖励

只接受零进度且正分的首个自然局，原 1、2、3 型计分权重为 10、15、40，成功采花计数须与原包相符。单局上限为 1020，接受后的日分低于 2000。成功提交一次原记录、日分、累计分、最高分、一次收获、日奖资格及回执，记录时间取提交时离线时钟。活动与游戏键独立于原活动缓存，每个 Profile 槽使用独立存档。 [第 1 期事务规则](../patches/lua/OfflineHistoricalMini1.lua) [历史事务共用部分](../patches/lua/OfflineHistoricalMiniGame.lua)

任务 `70460101–70460112` 校验原条件 `267`、原条件参数及等级开放条件，首局只达成 `70460101`。任务行 UID 是稳定的本地正 int64 映射，通过存档槽、活动、游戏及任务序位派生。原日奖为深谷之花 `21001001×100`，原首档为精良磨石 `21010102×10` 与深谷之花 `21001001×300`。领取资格、奖励、库存和回执通过现有 Profile 与 Bag 事务原子更新。已结算同局不同序号返回原收据，同序号重放原回执。拒绝、只读、重放和重复领取均跳过外层能量更新。 [历史事务共用部分](../patches/lua/OfflineHistoricalMiniGame.lua) [Bootstrap 路由](../patches/lua/OfflineBootstrap.lua)

两期复用现有历史账本、UID、奖励事务、原客户端接口锚点安装与恢复、各自的发送来源认证及原响应监听过滤。共享选择状态由 Bootstrap 显式传给两个原窗口桥，兼容外置 `Offline*` 模块每次重新加载的行为。同 ID 普通活动保留原 `ActivityDungeonData`、MiniGameData 和普通请求权限，迟到历史回应只释放原等待项。Mini2 的原合成回调、原继续游戏、物理保护及公开入口继续使用既有接口。 [外置加载器](../patches/offline.lua) [第 2 期窗口接线](../patches/lua/OfflineHistoricalMini2UI.lua)

## 宿主验证

原 Mini1 游戏窗、控制器、服务、倒计时、结束提示、提交、主窗、记录、任务窗及共用 `ActivityDungeonService` 以冻结 `outputs/game-code-134405` 指令和常量重新汇编为 Lua 5.4 宿主字节码。保留原 Lua Net、Handler、MsgWaiter、原表、Profile 和 Bag。宿主替身提供 Unity/FairyGUI 原生边界、资源与动画回调、protobuf 编解码接口及测试文件 IO。原造花、计时、点击计数、原协议字段生成和原奖励消费在宿主执行，Unity 真机资源和操控反馈待验。 [宿主测试](../tests/test_offline_historical_mini1_lua.py)

| 命令 | 结果 |
| --- | --- |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py --basetemp=build/pytest-mini1-red` | RED，6 例均在缺少花田采撷历史菜单处失败。普通沙箱尝试先报 Windows Lua `WinError 623`，沿同命令受控重跑得到测试断言。 |
| `python -B -m pytest -q --tb=short tests/test_rpc_coverage.py --basetemp=build/pytest-mini1-coverage-red` | RED，18 通过，覆盖总表的原部分实现标记失败。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py -k 'stale or deferred' --basetemp=build/pytest-mini1-lifecycle-red` | RED，旧结果动画触发新局窗口，延迟倒计时关闭丢失原开局凭证，2 例按预期失败。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py -k 'stale or deferred' --basetemp=build/pytest-mini1-lifecycle-green` | GREEN，2 通过，7 个定向筛除。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py --basetemp=build/pytest-mini1-frozen-ui` | GREEN，9 通过，0 跳过。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_rpc_coverage.py --basetemp=build/pytest-mini1-focused` | GREEN，111 通过，0 跳过，最终运行 43.59 秒。 |
| `python -B -m pytest -q --tb=short --basetemp=build/pytest-mini1-full` | GREEN，382 通过，0 跳过，最终运行 117.99 秒。 |

第 1 期真实 30 秒原控制器宿主回放采集 `{2,1,1}` 得 75 分，过期清除和重复点击不计数。覆盖原面板、原记录、双领奖、主档和备份零写断言、写盘失败、单局重送、反复领取、另槽和冷启动、两期及普通同 ID 读写隔离、原监听再入与迟到回复、原接口缺失及持续撤销异常恢复。第 2 期额外执行已留档四组原物理轨迹和连续微步回归。 [第 1 期用例](../tests/lua/offline_historical_mini1_test.lua) [第 2 期原物理回放](../tests/lua/mini2_physics_replay.lua)

## 独立评审后的异步生命周期修复

修复提交 `65261470f812b1059aaa45438f1a4414be95e598`。

评审用冻结原字节码复现两种顺序。原 `OpenSubmitWindow` 已返回但结果窗的 `OnInit` 尚未执行，会丢失动态调用栈中的局凭据。旧倒计时的资源就绪回调如果晚于新窗打开，会读取新场并关掉新倒计时。 [独立评审](codex-historical-mini1-review.md)

原合法倒计时启动时，为原游戏窗共享的 `submitlist` 槽建立本局独有的列表。原点花函数填充该列表，原结束提示的回调据列表身份登记提交窗，原 `OnInit` 消费一次授权，并在资源就绪时再次验证当前局和本结果窗。测试用两个都得 75 分的原自然局，推迟旧结算窗初始化至新结果窗就绪后，另验旧窗、重用原参数和伪造同内容列表均无法重新绑定。设置关闭后仍保留已发列表的来源辨识，弱键随窗口参数释放。 [窗口修复](../patches/lua/OfflineHistoricalMini1UI.lua)

原游戏窗和原倒计时窗在打开时各分配本地窗口代次，当前倒计时才可经历资源就绪、原动画及原关窗消息后发出本局启动。原游戏窗就绪和原倒计时完成的先后允许交错，原控制器只在两者齐备后启动。两个代次仅沿本地窗口桥传递。用例覆盖旧资源回调及旧 `OnInit` 穿过关闭、切换 Mini2 与重进、合法的延迟关窗、第一次落盘失败以及原确认退出。 [原窗口时序用例](../tests/lua/offline_historical_mini1_test.lua)

| 命令 | 结果 |
| --- | --- |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py -k 'delayed-submit or stale-countdown-ready' --basetemp=build/pytest-mini1-async-red` | RED，2 失败，分别为原结算按钮未绑定和旧倒计时回调关闭新倒计时。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py -k 'delayed-submit or stale-countdown-ready' --basetemp=build/pytest-mini1-async-green` | GREEN，2 通过，9 个定向筛除。 |
| `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_loader_lua.py --basetemp=build/pytest-mini1-async-focused` | GREEN，95 通过，0 跳过，39.65 秒。 |
| `python -B -m pytest -q --tb=short --basetemp=build/pytest-mini1-async-full` | GREEN，384 通过，0 跳过，131.50 秒。 |

## 待集中核对和设备验收

暂挂第二局起、零分、提前退出记账、触及或累计跨过 2000、每日次数和记录保留上限、原服跨日规则。两张次数表仍各为 `999999` 与 `2`，本地首局边界独立于该差异。既有离线日标志只阻止未经证实的新写入，成绩及已领权益保持冷启可读。原服务任务 UID 分配、结算错误码触发与通行证联动仍需同版样本。 [原规则缺证台账](../docs/original-rule-gap-register.md)

设备待用固定包和隔离槽验证设置入口、原 3·2·1、实际点花及暂停取消、30 秒自然结算、原记录、原奖励显示和库存、冷启及两期切换。当前结果来自宿主。完整 49 期及其他阶段仍按总计划逐项验收。
