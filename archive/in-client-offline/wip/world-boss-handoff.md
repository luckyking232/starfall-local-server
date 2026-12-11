# 世界 BOSS 实现暂停交接

2026-12-08。工作目录 `<WORKSPACE>\starfall-offline`，固定基线和当前 HEAD 均为 `c619508aca4b5b7173ec0f5868231a493d37101f`。按根代理指示冻结工作树，未暂存、提交、stash、回退或部署。根代理在独立工作树先修原竞技父子窗口生命周期。本稿所列世界 BOSS 变更仍在当前工作树。

## 任务所改文件

| 状态 | 文件 | 当前内容与复用点 |
|---|---|---|
| 新增 | `patches/lua/OfflineBattleSupport.lua` | 从已审竞技移出阵容校验、精确整数、默认值等价、codec 往返、ASCII hex 与 checksum。保留竞技镜像坐标、地图人数和建筑解锁由调用者提供。 |
| 修改 | `patches/lua/OfflineArena.lua` | 接公共 helper。竞技术语和原调用路径保留。父子窗口 scope 未改。 |
| 修改 | `patches/lua/OfflineArenaTransport.lua` | 仅移用公共等价和响应预编码；scene 5、job、确认和 dispatcher 路径保留。修复竞技运输若也点到本文件，合并时保留其生命周期修复。 |
| 新增 | `patches/lua/OfflineWorldBoss.lua` | 冻结 9 期、独立 `localWorldBoss`、原投影和布阵、基于现成单位/种子的原场景 34 备战、战报验证、原子最高分及单份 ASCII 完整战报、局内退出零写。 |
| 修改 | `patches/lua/OfflineBootstrap.lua` | 3001/3002/3003/3004 接线，1510 保留 frost 加同源投影；1901/1902/1906/1503 独立分流、原 codec、原 MsgWaiter、原实时结果消费。将 Arena 已用的玩家战斗字段提为一处。 |
| 新增 | `patches/lua/OfflineWorldBossUI.lua` | 懒装原主窗、编队、日程、总榜和奖励预览的适配。原主窗点击期次标签弹出上下期选择，当前期持久化；原异步 ready、发请求及回调按打开实例保护；保留原模型/动画/详情/商店路径。 |
| 修改 | `patches/offline.lua` | 三个 Lua 模块白名单，及原窗口 require 延迟安装。 |
| 修改 | `tools/rpc_coverage.py` | 新增核对实际挂载的世界 BOSS 路由说明及 3003 明确暂挂。修正竞技检测兼容现有 transport 变量名。尚未重算输出台账。 |
| 修改 | `tests/lua/offline_bootstrap_test.lua` | 按 `world-boss-` 测试入口调用独立 Lua。 |
| 新增 | `tests/lua/offline_world_boss_test.lua` | 真 Profile、原 WorldBossService/ScheduleService/FormationService/BattleService/MsgWaiter，及冻结 Schema 的宿主 wire codec。已写首个 services 用例。 |
| 新增 | `tests/lua/offline_world_boss_original_runtime.lua` | 测试专用私有 Lua 环境，接受 1901 生成的输入，运行冻结字节码并以原 `leftTotalDamage` 对照。文件已写，尚未从测试接上或运行。 |
| 新增 | `tests/test_offline_world_boss_lua.py` | Lua 测试入口，目前只有 services 调用。 |

当前竞技/本地 DNS 已修改的文档、未跟踪用户交接档、profile 目录以及旧临时目录均和本任务无关。世界 BOSS 正式报告尚未生成。

## 已观测测试

- RED 命令 `python -B -m pytest -q --tb=short tests/test_offline_world_boss_lua.py --basetemp=build/pytest-world-boss-red`。普通沙箱 WinError 623 后受控同命令复跑。补齐宿主缺失的 `UIMgr.HideWindow` 后，基线输出缺 `GetWorldBossScheduleReq`，断言 `original chained 3001 callbacks ran: expected true, got nil`，`1 failed in 0.59s`，无跳过。
- 中间 GREEN 命令 `python -B -m pytest -q --tb=short tests/test_offline_world_boss_lua.py --basetemp=build/pytest-world-boss-green`，受控执行，`1 passed in 0.44s`，无跳过。覆盖原双 3001、3002 与 1510 内嵌 worldBoss 正文等值、1902 独立可为空、原 1901 消费进入实时分支、4096 种子和精确 int64 UID。该运行早于后续 SceneInfo 保护、覆盖更新及下述测试运行器的半完成接线。

## 恢复施工起点

1. **先接齐半完成测试签名。** `offline_bootstrap_test.lua` 已新增透传 `arg[4]`，`offline_world_boss_test.lua` 的返回函数当前仍是 `(root, case, directory, flush, eq)`。改成 `(root, case, directory, runtime, flush, eq)`，再从 Python 传入已核字节码目录。当前工作树冻结时存在这一不匹配，不能引用中间 GREEN 宣称当前测试通过。
2. **从原 1901 实跑并结算。** build 的 `codex-world-boss-runtime-research/host`、`modules.json`、`required-weak-phase1.txt` 及原强队三组完整结果可作现成证据。冻结宿主模块也都在 `outputs/game-code-134405`，干净回退可按既有竞技测试原 opmap 做指令往返。将真实 1901 的 `initialized.initData` 传入新增 test runner，由实际 `BattleService.ChallengeStageReq` 消费原战报并验证账本。三组缓存结果只可称独立宿主对照。
3. **补世界 BOSS 事务和 UI 回归。** 原实时自然失败也记总伤害，较小/相同/较大比较及快照不追改；错槽、过期备战、同/异网络 seq、前/后 Copy、丢响应、ASCII 损坏以及本槽经济、原归档、PVE10000/竞技5不变。测三组映射、九期以及原窗口旧 `SetViewAsync` ready 和原编队确认晚到。宿主 `music_host_pb.lua` 没有完全模拟 float wire，如需要浮点操作样本用真正 Schema 做补充。原窗口编队确认和原结果数据/时间轴仍须根实机验证。
4. **优先自审的实现边界。** 原客户端 `BattleData.GetAllUnitData()` 从 `actorRight.monsterGroupId` 而非直接从 stage 展开怪物，已填原组并留 `unitList={}`。原战斗进 `BattleMgr.InitBattle`，提交 1503 后才走原 `DealChallengeStageRsp`。`protectOriginalSettlement` 屏蔽原通用 AdventureMgr scene34 胜利时额外拉 1501，继续用原结算分发，尚需真用例核验。证据仅证明原实测报告的末态和轨迹结构，自审检查对可合法出现的单位数据不过严。当前 UID 拒绝整个非高位区用于隔离原序号和召唤，需复核已有本地正当低 UID 与实机会话的适配，原账号精确高位卡不重编码为 double。每期相同最高保留第一次本地快照。备战 `initMd5=""` 沿已审客户端边界，原 1503 正常分支不填该字段，原服算法未知。
5. **检查幂等与窗口特殊情况。** 当前同会话 `prepared` 暂存完整备战表，重放鲜活和冷回执的 UI 分发分开；评估把互斥限制明确落在同一布阵打开实例，避免连续两次 1901 提交替换活战预约，并减少当前会话重复备战内存。确认 Root 的竞技层级修复有无可复用的原窗 API，再核对 WorldBoss→Formation→CardTips/Battle 的可见/隐藏/关闭语义。本次没有修改 ArenaUI，也没有以其 `IsWindowOpen` 判定给 WorldBoss 补猜测。
6. **验收后固定提交。** 为覆盖脚本补实际挂载测试，重算正式 `outputs/rpc-coverage.json`。完成一次聚焦和一次标准，记录准确时间和跳过数，再写正式 `outputs/codex-world-boss-original-battle-report.md` 并明确文件清单提交。原 3003、日切、并列分位及期榜邮件继续待核对。宿主结论不替代根原 APK 验收。
