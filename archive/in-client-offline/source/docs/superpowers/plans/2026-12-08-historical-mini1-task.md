# 花田采撷原客户端首局事务 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** 在独立且明确标记的本地历史入口中保留第1期完整原30秒采花对局，接通有原依据的首个自然正分局、记录、日奖和首档任务。

**Architecture:** 继续原客户端Lua窗口、控制器和服务；按原自然结束与原提交路径绑定内存局凭据，使用现有Profile和Bag原子事务。历史上下文、请求来源和响应消费与普通同ID活动及已实现Mini2严格隔离；复用已有历史事务与作用域机制，必要的公共提取随本任务回归，不复制整份大型UI桥。

**Tech Stack:** Lua5.4、冻结134405原客户端字节码、原protobuf、现有pytest/Lua测试与Android设备验收。

## Global Constraints

- 用户要求：保持原版要求，缺证据的分支暂挂，最后集中核对。不得补造原服规则或空成功。
- 不改冻结原资源、原控制器随机与频率、30秒计时、音画、花消失和得分，不改全局时间或Mini2物理保护。
- 原活动70060501、分期70440001、show_id1、小游戏70441001；归档真实存在同ID普通活动，不能仅凭ID切到历史状态。
- 历史入口明确显示“本地历史模式”，原功能与丰盈仓廪入口均保留。退出后普通上下文不受影响。
- 不访问真实游戏服务器，不改Profile格式/事务核心，不动设备、正式档、根STATE或SDD台账。

## Task 1: 原采花与有据首局的完整离线链

**Files:** 新建patches/lua/OfflineHistoricalMini1.lua和OfflineHistoricalMini1UI.lua；最少修改OfflineBootstrap.lua、patches/offline.lua、历史入口菜单接线、tools/rpc_coverage.py、docs/original-rule-gap-register.md及相关测试。为避免两个大模块逐字复制，可新增窄公共历史事务/作用域模块并让Mini2保留原公开接口；必须同时回归原Mini2全部隔离/安装恢复/物理场景，不进行其它系统重构。冻结outputs/game-source-134405、outputs/game-code-134405只读。

**Interfaces:** 消费现有Profile.new_store/settle_once、Bag.parse_permanent_item_reward/grant_permanent_item，以及历史UI.capture/current/dispatch/committed对应的原请求来源契约。三个小游戏RPC仍共用10810/10811/10812；10804只按本期真实任务归属及本入口原请求来源分流。局凭据不得出现在protobuf字段中，不提供测试专属生产绕过接口。

- [ ] **Step 1: 查原契约并建立失败用例。** 先读outputs/codex-mini1-original-contracts.md及该报告所指原Window/Controller/Service/Task，尤其提前退出同形包、同ID普通归档和两表次数冲突。用原冻结可执行窗/控制器及Service建立正常30秒自然结束的RED；Unity/资源/codec替身范围明确。已有Mini2实际字节码转换工具可复用，不把反编译坏枝改成想象规则。

```lua
-- 原自然结束提交必须保留这些字段；仅字段正确不构成可信局。
local expected = {
  activityId=70060501, gameId=70441001,
  records={counts={[1]=2,[2]=1,[3]=1},point=75,stamp=0}, playSec=180,
}
-- 未开原局、尚未自然结束、同形的提前退出、外来局与伪造counts均零写。
-- 原采集成功才累计counts；过期清理和自然收尾不算采花。
```

- [ ] **Step 2: 实施领域与原事务。** 状态仍按slot/activity/game分开，读零历史不得初始化落盘或推进能量时钟。只接受零进度起始的首个原自然正分局，counts仅原1/2/3型、非负精确整数，point逐原game_config(10/15/40)一致，原上界1020、结算后日分低于2000、playSec固定180，原未赋extStat保持默认。存record、累计/日分/最高分、一次完成量、日奖资格、稳定精确int64任务UID和局收据成套原子提交。UID是明确的本地持久身份映射，不伪称原服算法。

```lua
-- 原配置和当前原局皆需核对，不能单靠此算式接纳通用RPC。
local point = (counts[1] or 0)*10 + (counts[2] or 0)*15 + (counts[3] or 0)*40
-- 首自然正分局后：records恰加1，miniScore/miniDailyScore=point，
-- miniDailyNum/completedHarvests=1，miniHighScore=point，miniDailyStat=FINISHED。
-- 原日奖：21001001×100；首任务70460101：21010102×10、21001001×300。
```

任务70460101–12按原条件267/{次数,70060501,70441001}及open_condition70020100:1显示真实状态，首局只达成首档。原日奖和首档原按钮可领，重复新seq按资格零写，同key回执原文优先。奖励使用Bag原有int32掉落/int64库存验证和准确UID，失败不得发成功回包或半写库存。原活动分期任务70410101–40与通行证70450103不混作小游戏任务或额外发奖。

- [ ] **Step 3: 接原场、自然结束与UI来源。** 保留原主窗、原321倒计时、30秒对局、点击花/消失动画、暂停取消、自然收尾及结算窗，原Service继续组装原请求。凭据从原实际开局、成功采花、自然结束与对应提交窗传递；原提前确认退出也是counts/point/180，不能以入参猜结束来源。暂挂退出需明确提示且能回原主窗，不把未结算局算收获。菜单可实点，至少显示本地历史和花田采撷名称。

同序号/同局不同序号只提交一次，重新打开UI不能重复授权旧场；不同模式请求、普通同ID请求、重入发送及迟到回包不能读写或刷新另一个历史模式。原多个Service监听相同号，仅消费本次所属监听器，原Waiter仍在正确时机释放。原接口锚点先检查、安装全或无，持续undo异常仍逐项尝试恢复；不降低已审Mini2保护。

- [ ] **Step 4: 明确缺证。** 第二局及以后、零分、提前退出结算、触及/跨过2000分、冲突的每日次数上限、记录保留上限及官方跨日继续暂挂。已有日标志最多阻止未证转日，不重置/补次数/清空记录。保留已提交账本和权益用于冷启。禁止把stage.game_day_num999999或独立game_day_num2任一项擅定为第1期完整规则，禁止自定05:00。

- [ ] **Step 5: GREEN与回归。** 覆盖原自然局计数和原发包、提前同形包拒绝、有效首局和结算前不写、同局同/异seq重送、日奖/任务同异seq重领、主档/备份/另slot字节、写盘失败、原成功监听与奖励呈现、原缓存/新Profile冷启。覆盖Mini1历史↔Mini2历史↔普通同ID三方发送/监听/任务隔离，后台迟到回复、安装失败恢复及缺原锚点可恢复。只读/拒绝/无变更/重放均跳过外层能量时钟。保留Mini2四组原物理轨迹和连续微步实际执行。

Run: `python -B -m pytest -q --tb=short tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_rpc_coverage.py --basetemp=build/pytest-mini1-focused`（按本仓库实际测试文件名核准）。Expected: 全部通过，报告替身及真实字节码范围。随后一次`python -B -m pytest -q --tb=short --basetemp=build/pytest-mini1-full`，不得以跳过关键字节码回归宣称测试全绿；自审、diff --check、只提交本任务文件。

- [ ] **Step 6: 交付独立复审。** 输出outputs/codex-historical-mini1-report.md：证据→实现、原UI/原包契约、可信自然局来源、本地身份映射、共用机制提取范围、RED/GREEN命令和结果、提交、缺证及设备待验。根固定包通过独立复审后，实点原30秒局/自然结束/领奖/冷启；此前不得把宿主绿测试说成原APK验收。完整49期和其它阶段仍待逐项实施，不以此子任务替代用户总目标。
