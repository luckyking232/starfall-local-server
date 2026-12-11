# 荣耀之地原战斗隔离求解 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** 以原PvP战斗服分支计算真实双边战果，随后接原竞技请求、首播和持久战绩，持续完成已批准第6阶段。

**Architecture:** 在现有VM内建立无主全局回退的私有_ENV、require、配置与标准库表。模块来源是官方资源内未改的物理TextAsset。原战斗代码负责逐帧选择、伤害与胜负，适配只负责隔离、分批调度和明确失败。后续独立竞技事务提交同一结果并交原UI回放。

**Tech Stack:** 原APK Lua6.6/custom bytecode、冻结134405、Lua5.4宿主回转、Profile settle_once、原protobuf、pytest。

## Global Constraints

- 用户决定：“保持原版要求，缺证据的分支暂挂，最后集中核对”。本地竞技已获授权并必须明示；不得编造真人、原机器人组、真实排名、赛季发奖、日界、CD或支付。
- 任务1仅是原求解依赖，不能代替完整竞技或完整游戏；其后任务2/3与七阶段继续实施。
- 仅一名生产实现者。不改设备、正式档、冻结原文件、根STATE/SDD，不重构无关PVE/事务。先RED再GREEN，独立规格及质量复审通过才部署。
- 基线28457fdeffdb2f126e7319474a2a9862981a7b51；市集4笔成交/3拒绝及冷重放通过，三个保留档未变。
- 依据outputs/codex-arena-simulation-contracts.md、outputs/codex-arena-isolation-design.md；研究脚本作为证据，不能直接整份复制进产品。
- tools/extract_lua_bundle.py给物理`1b4c756100`插54；outputs/game-code-134405是宿主规范化件，原VM直接加载会format mismatch。APK已实测原TextAsset BaseArenaLevel408B、BattleMgr5664B在私域加载及语义正确，主全局/原窗口/全档不变。生产只从原bundle读m_Script，不手工修头。

## Task 1: 可复用原求解器与原字节交付

**Files:** 新建patches/lua/OfflineArenaSolver.lua，确有需要可分OfflineArenaRuntime.lua；新建tools/arena_runtime_assets.py复用original_lua_bundle.py/lua_bundle.py；新建tests/test_offline_arena_solver_lua.py、tests/lua/offline_arena_solver_test.lua及最少资产测试。外置模块清单作最小接线，不接竞技RPC。不把7.9MB生成文件或外部solver工程复制进源码。

**Interfaces:** `Solver.new({read_module=function(name) return bytes end,clock=function() return monotonicSeconds end})`；`solver.start(initData)`返回任务；`task.step({maxSteps=32,maxSeconds=.01})`返回`{status="pending"|"complete"|"failed"|"cancelled",result=?,error=?,stats=?}`；`task.cancel(reason)`丢弃未完成求解。complete.result来自原MessageSendToGameServer，不能自造win。若原路径要求调整接口，先说明依据，保留这些调用方能力。

- [ ] **Step 1: 依据与RED。** 读原BattleMgr/Control/Data/Scene、ScriptList、Util/TableData。build/codex-arena-isolation-research已有probe.lua、prepare.py、native-raw-closure/provenance.json。宿主原同步与批次全结果相等：40:1胜1271帧5055/2377伤害、1:40负1270帧2365/5055，各4+4状态/8单位/4总攻。围绕新生产接口写具体失败用例，不能把复制研究脚本后的GREEN充作RED。
- [ ] **Step 2: 私域。** 仅传基本函数和私有标准库副本；私有_G自指、package.loaded/TableData和原模块状态独立，无_G元表回退，不给CS/Net/UIMgr/io/debug/主档能力。外部白名单read_module读验证过的字节，原代码只见私有require。math.random/randomseed拒绝，使用非空randomSeeds，不改主RNG。安全配置索引可按需加载；入出为有界深复制纯值，无函数/userdata/元表/循环及引用泄漏，保持int64精度。
- [ ] **Step 3: 可交付字节。** 资产工具核对官方bundle大小/MD5，原样复制m_Script，输出版本目录与模块SHA/原bundle来源清单。不调用补54提取器，拒绝路径穿越、重复异内容和已有不同目标覆盖。PC原字节回转与设备物理raw明确分开，无文本fallback掩盖缺模块。补带印章/徽章/建筑/图鉴等输入需要的模块时建立准确索引，缺配置明确失败。先复用66模块7,943,938B闭包的已有来源证据，避免重做逆向。
- [ ] **Step 4: 分批。** 原InitBattle({initData=...},true,false)、DealPreBattle、逐次UpdateProcess、Stop/MessageSendToGameServer保持，仅替换私域Start驱动，在原帧边界按步数/时钟预算让出。初始化/模块解码/清理也记录实际耗时，单帧可能超过预算，不虚称硬实时。技术守卫只明确失败，不能造超时战果。同控制器并发任务明确排队或拒绝，不重置活动私域；终态重复step稳定、cancel/失败丢弃脏环境，下个任务干净，只产出一个真实结果。
- [ ] **Step 5: GREEN。** 原字节核心真实运行胜/负、同域胜负胜、独立域同输入、同步/批次全字段相等，输入未变、主全局/标准库/package.loaded/RNG未变。schema往返保int64；坏输入/非法低UID/缺字节/加载失败/单帧错误/取消/旧终态后新任务/预算不漏帧有明确断言。宿主具备依赖，关键场景不得跳过后称全绿。
- [ ] **Step 6: 交付。** 一次聚焦覆盖新测试、Bootstrap及原Battle测试（按实际文件核准），`--basetemp=build/pytest-arena-solver-focused`；一次标准`python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-full`。diff --check、自审、显式提交仅任务文件。outputs/codex-arena-solver-report.md记录依据/接口/来源/RED与GREEN准确命令结果/完整SHA/原生待验。给根无假活跃全局哨兵的原生调用器，原APK完整胜负/codec/性能由根验证。

## Task 2: 原竞技完整本地请求链

Task1已在e608通过独立复审、原APK全闭包和codec；详细接线简报见2026-12-08-arena-practice-chain-task.md。后续补证发现原cap5不能证明胜负扣次或时点，原计次/排位运营继续暂挂；不采纳首轮五次本地配额，不把以下原排位目标当本轮已实现。先接用户已允许本地模拟中的原NPC对练与真实战报，仍须继续完整七阶段。

- [ ] 原Journey/Arena入口、稳定本地NPC身份、所有榜/战绩/结果可见“本地模拟”；真实归档只读并与localArena域分开。50301101图与50300101四卡模板不冒充原随机机器人。
- [ ] 原10101/10102/10112→1902/1906槽5→1901(scene5/rank/uin)→1503先取完整权威战果→原首播/跳过/结果。真实拥有卡和站位/容量/队长/总攻/建筑校验、NPC1414详情、10117/10106防守保存。不能用PVE客户端win代替PvP。
- [ ] slot/session/seq/对手/冻结阵容和种子绑定原子事务；取消/切槽/错对手/重试/崩溃零或一次提交。原T390换位条件已证但不越过未知原资格/计次建立排位结算；本轮对练只存真实战果与战报。未知原经济/赛季/日界/CD/奖励继续暂挂，不暗发成就、荣誉或奖励。
- [ ] 10103/1905持久真实完整BattleCompleteData、独立recordUID和seqID，原数据/时间轴/回放；不生成未计算防守来袭。规则与原奖表可查但不假领奖，补全部实际发送RPC并记录缺证。

## Task 3: 原客户端阶段验收

- [ ] 独立研究档普通shell原竞技至少一胜一负，核对首播/跳过/结果/时间轴、冷重启战报、换位、保存布阵、NPC详情，以及主线/历史活动/库存无污染。
- [ ] 新旧序号幂等、错对手/坏记录/缺配置/技术超限/取消/切槽/等待退出、失败恢复与多档核对。不以研究对局宣称完整竞技或完整游戏验收，继续全部七阶段与集中缺证核对。
