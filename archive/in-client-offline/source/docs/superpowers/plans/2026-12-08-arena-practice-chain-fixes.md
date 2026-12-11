# 原NPC对练复审边界修复 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 关闭8bb6455独立复审复现的三项Important，再进入原APK实点；不扩张原排位/次数/经济规则。

**Architecture:** 在原窗口异步视图改状态前绑定打开代际；所有首次战果派发共用最终资格门；战绩读取逐项隔离坏索引，保全可读条目和原始存档。

**Tech Stack:** 原有OfflineArena/UI/Transport、原异步窗口及MsgWaiter、真OfflineProfile和已审原求解器、现有pytest宿主套件。

## Global Constraints

- 原主任务 `2026-12-08-arena-practice-chain-task.md` 的全部约束继续生效。用户缺证分支暂挂；本地NPC对练不计场次不参与排位，真实原内核和单份ASCII战报保留。
- 原候选8bb64559894ae61a04318438359d7dc9f78c135c尚未部署；421标准0skip属于该初版，不把它写成修复后全量或原APK证据。根当前设备仍28457fd/mini1-ui-calibration606，普通UID2000/Home/裸Net已重新实取。
- 唯一生产实现者顺序交接：本地DNS实现者固定提交并停止修改后，根另给本修复BASE。不得并发动生产。其它只读报告和根STATE/SDD未提交不能收进去。
- 只改本次具体缺陷及必要回归/报告；不重构求解器、保存层或整个窗口框架。不用原生层可能取消回调作为Lua无保护的豁免，不提前require原懒加载资源。
- 根负责STATE/SDD、固定包复审和设备。实现者不得ADB、改设备/hosts/CA/代理/私档，不git add .。

## 唯一修复任务

先读以下证据：

1. `outputs/codex-arena-practice-chain-review.md`（完整裁决及三项Important、两项Minor）。
2. `build/codex-arena-practice-review/boundaries.lua`（原ArenaWindow的晚回调、混合有效/无效索引、已提交回包离窗三反例）。
3. `outputs/codex-arena-practice-chain-report.md`（现有原服务/真Profile/原字节码测试与初版准确命令）。

### 1. 原SetViewAsync按打开实例保护

`OfflineArenaUI.lua:147,339` 当前只在调用OnInit时登记scope/panel，不保护原SetViewAsync闭包。旧原ArenaWindow回调在关闭/重开后写全局模块uis、渲染旧com并发10101，继承新scope；延迟RPC检查发生太晚。

- 在原OnInit调用时捕获对应打开实例/代际，以现有可复用的bridge/proxy/懒加载守卫方式保护原SetViewAsync的完成回调。拒绝发生在回调写模块局部状态、渲染或发请求**之前**。
- 同一修复覆盖本任务实际追踪的各面板，按窗名各自代际，关闭/离开使相应旧代际无效。保留原bridge参数、argTable、方法self、SetViewAsync的返回及有效回调参数；不能直接改变所有Window或抢先加载资源。
- 不假设“窗口当前开着”就属于这个打开实例。加入关闭后回调、关闭→重开后旧回调、两代相反就绪、子面板新旧混投以及没有可见原窗口时旧回调的原回调测试；当前有效回调仍能完成原初始化与原请求链。
- 原APK晚OnClose与新同名窗的实际框架时序仍由根校准，不拿宿主手工投递当native事实。不能为了通过测试直接清新窗uis或吞掉真实错误。

### 2. 所有1503首播路径共享最终资格

`OfflineArenaTransport.lua:210–224,298–303` 的已提交回执重试经defer→publish，缺普通update的formation_open门。反例在context/choice/confirmation未变而Formation不可见时，实际dispatch一次101503，原监听将重开战斗。

- 原普通求解成功、写后错误恢复、已提交重试和重复网络序号恢复使用同一最终派发资格。持有正确槽/session/原确认/选择/面板代际、仍可首播的原布阵以及实际未消费waiter，才可给成功首播回包。
- 在**最终延迟回调执行时**再核验，不能只在入队时核验。无效订阅逐项清自身waiter，不关闭其它请求的等待；不发成功回包、不重开BattleMgr。
- 已落盘结果保持不可变并可从1905读取，离窗不回滚已提交战果；有效重试仍能从首次回执恢复，已经首播的重复不再次首播。
- 覆盖review原反例、publish排队后隐藏/关闭、关闭重开不同布阵、同/异网络序号及有效恢复的相邻情况；检查对应waiter释放计数和真实原监听调用数。

### 3. 坏索引不挡住有效战绩

`OfflineArena.lua:510–519` 目前10103对每项直接recordFor，一条悬空索引令整表失败。原域可能还有真实有效战报，应可继续列出和读取。

- 按项检查索引及记录身份，混合有效与无效时返回其余真实可读记录，保持原有效顺序和准确UID。没有原战报不造一条替代，不把别槽/错玩家/错NPC记录混入。
- 读取只读；坏索引/载荷和原始证据保留，不自动删除、回写“修好”存档或重建历史战斗。记录可核对的坏项诊断；坏目标1905继续明确拒绝并释放自身waiter。若没有任何有效项但有损坏，应区分真正无战绩与损坏，不能伪造正常空历史。
- 原有效数据、时间轴和回放仍共用同一原字节；一条坏项不能让另一条已经成功计算的战报失去入口。测有效+缺项、错误绑定、坏内容/重复索引等与现有正常列表的必要相邻边界，不另造保留期/排序运营规则。

### Minor台账

原防守level字段用于正式匹配，当前原编辑器未设置，本地默认0不是已证匹配等级。覆盖工具按Bootstrap标记给整组partial的静态判据也有漏检风险。这两项在review列为Minor；本轮若不改运行行为，把证据、范围和后续检查留在同一报告，根在最终全分支审阅时继续跟踪。不得为了完善该字段猜原正式匹配或扩张为陌生覆盖框架。

### 执行与交付

- [ ] **先RED。** 在现有 `tests/lua/offline_arena_test.lua` / `tests/test_offline_arena_lua.py` 内或最少新用例纳入上述三反例，使用原回调及真Profile；用最小case证明对应预期失败，不以环境权限失败当RED。
- [ ] **依次GREEN。** 实现上述窄修复，原正常窗口初始化、原Service自动1503、真实胜负/合法建筑和原回放关键用例保留。
- [ ] **必要聚焦。** 至少跑实际新arena用例、`tests/test_offline_arena_lua.py`、`tests/test_offline_bootstrap_lua.py`、`tests/test_offline_profile_lua.py`、`tests/test_offline_profile_json.py`、`tests/test_offline_loader_lua.py`及真实受影响的相邻UI用例，使用 `python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-practice-fixes` 加核准文件。若改通用hooks、loader或Bootstrap行为，相应扩测；已有同代码标准不机械重复。
- [ ] **固定交付。** 自审及diff --check，只显式提交本修复生产/测试文件，并将修复证据追加 `outputs/codex-arena-practice-chain-report.md`（保留初版结果/审查）。准确给BASE/HEAD、三项RED/GREEN、命令/输出/skip/time和Minor处理。Git按需受控权限，同原命令cwd；不触根文档/其他候选/私有存档。
- [ ] **独立复审。** 根生成BASE..新HEAD的唯一修复包，回到同一reviewer，仅审三项修复和具体回归，确认每项关闭后再部署。原APK UI/codec/冷启与性能仍为根Task3，宿主绿不替代。
