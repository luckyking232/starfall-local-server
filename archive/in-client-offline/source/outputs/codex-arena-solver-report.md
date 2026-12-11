# 荣耀之地原战斗私域求解器

## 交付范围

本次实现荣耀之地原 PvP 求解依赖。原 `BattleMgr.InitBattle`、`BattleScene.DealPreBattle`、`BattleControl.UpdateProcess` 和原 `Stop` 决定完整战果。私域替换 `BattleControl.Start` 的循环驱动，并检查即将登记的原实体 UID。调用 `InitBattle({initData = input}, true, false)` 返回后，按批推进原更新，读取原终结分支写出的 `MessageSendToGameServer`。

开发基线 `e3563c5050b3dc4ea6510c9d488b9c9e88919cb6`，分支 `codex/full-offline-continuation`。原设备比较基线 `28457fdeffdb2f126e7319474a2a9862981a7b51`。实现提交 `10aa4a04a06d12244726f52a5060217b038a5044`。

竞技请求、排行、原 UI 首播、持久战绩及线上规则核对属于后续任务。Android 完整求解、原 codec 与游戏内性能由主会话验收。下文的结果均为本次宿主证据。

## 独立复审修订

修订基线 `9b34514736cbbecc6a7539d8d90bcfee59663771`，修订提交 `5e58601ffa572e801891cdc67230bd84d243a12f`。

**原召唤 UID 碰撞。** `BattleScene.lua:367–368,699–707` 初始化并自增原计数，调用 `BattleUnit.NewUnit` 后登记 `_unitByUid`。`BattleUnit.lua:400–415` 使用原计数生成实体 UID，原召唤使用偏移 100000。冻结模块的两个构造调用点分别是 `BattleScene.InitMap` 的网格和 `BattleScene.AddUnit` 的实体。私域在原构造器返回之后、原登记之前，用原 `GetUnitByUid` 查询刚计算出的实体 UID。发现同 UID 时立即失败并丢弃任务。网格继续使用原 `<10000` 命名空间，原 UID 生成、索敌、技能、排序和结算均沿用冻结代码。

40:40 原阵容左首角色 `10000204` 使用原时装及技能 `41012204` 一级。右首高位 UID 的对局保留原胜、1034 帧和 7327 / 2742 伤害，逐批与未改原同步结果全字段相等。仅将右首改为 `110009` 时，第 1 帧召唤 `2081` 产生建筑 `13000031`，重复 UID 会覆盖原登记。冻结同步对照为负、2508 帧、4242 / 7950 伤害。新守卫在第 1 帧返回 `failed`，结果为空，控制器随后重跑恢复原胜。无重号的原对局也接受 `110009`，并保留原同步全字段输出。

**大印章配置。** 原 `SealData.lua:148–156` 传入 `job:level:quality:addUpLevel`。原 `CardData.lua:494–535` 仅在匹配角色职业后读取相应配置，导致未知职业能静默进入战果。现在逐个检查队伍及单位录入的四段整数和 `BaseSealJob` 原职业，验证非空成长行的三个配置键。`OfflineSeals.lua:260–264` 用相同的三位子索引规则。已核验职业 1、2、4、5 的全零占位及合法成长记录与原同步完整结果一致。职业 3 或 999、越过职业边界的子索引和无原配置行的子索引均失败。

### 复审失败复现

在修订前使用初版聚焦的宿主回转目录，另加入从原 TextAsset 回转的 `BaseMonsterPart500.lua`，原物理资产为 8442 字节。下列两条命令均退出 1，并分别报告 `arena unit uid collision: 110009: expected failed, got complete` 和 `unknown arena sealBigAttrs job 999: expected failed, got complete`。

```powershell
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' tests/lua/offline_arena_solver_test.lua . uid-collision build/pytest-arena-solver-review-red/host
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' tests/lua/offline_arena_solver_test.lua . seal-validation build/pytest-arena-solver-review-red/host
```

同命令在修订后分别输出 `ARENA_SOLVER_UID_COLLISION_OK`、`ARENA_SOLVER_SEAL_VALIDATION_OK`。固定回归会从验证过的官方包重新回转原字节，两个原同步对照只合入各自所需的原 Android 配置分片 `BaseMonsterPart500` 与 `BaseMonsterPart2999`。

### 复审修订最终聚焦和全量回归

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-review-fix-focused tests/test_arena_runtime_assets.py tests/test_offline_arena_solver_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-review-fix-full
```

聚焦 `88 passed in 66.29s (0:01:06)`。全量 `404 passed in 172.57s (0:02:52)`。两轮均无跳过，修订补丁通过 `git diff --check`。

## 原模块和资产交付

冻结 Android 快照 `134405862109014364` 使用两份官方包。

| 官方包 | MD5 | 字节 |
| --- | --- | ---: |
| `assets_lualogic.bundle` | `a3823a6ad7a5012068c80df2e86ebe11` | 7,897,630 |
| `assets_luaconfig.bundle` | `904ee34c766c4bfeb496b9ebe55a1571` | 16,902,362 |

`tools.arena_runtime_assets` 验证两个包的官方大小和 MD5，逐个提取 `TextAsset.m_Script`，直接交付原物理 `1b4c756100` 字节。版本目录含每个模块的 SHA-256、字节数及原包来源。导出包含 **341 个模块、19,438,731 字节**，其中有 44 个逻辑模块、43 张配置表和 254 个实际存在的 `BaseMonster` 分片。现有目标内容一致时可重复导出，路径越界、重复异内容、不同现有目标均明确失败。

| 原模块 | 字节 | SHA-256 |
| --- | ---: | --- |
| `BaseArenaLevel.lua` | 408 | `1476c16eec60d67fb20a6c7bf76ce9f93df0eb504ce4d5770f7049a18251d0bb` |
| `BattleMgr.lua` | 5,664 | `c89cabfeb64260b256fb4d0651fc3741d3cb222d5e8af183017c5a11b5ccef6a` |
| `Proto.lua` | 435,569 | `299cc0f19fa5a217b3bd1a111dc3f0a104fa3c3fbdc4727cd1db3a421b10d2f9` |

本次生成的 `provenance.json` SHA-256 为 `b3b1ef8d37013079c5300363e276477db125c42398b97e66ecd620bbfa4a9017`。原 `Proto.lua` 在私域自行初始化 `ProtoEnum`。原 `TableData` 保留私有缓存，Android 配置实际引用的分片按需并入，官方索引中的分片缺失会使任务失败。

```powershell
python -B -m tools.arena_runtime_assets --snapshot resources/134405862109014364 --output build/pytest-arena-solver-native
```

宿主测试只在测试临时目录生成标准 Lua 5.4 回转件。先给测试中间数据添加宿主分解器需要的版本字节，通过锁定项目中的 opcode 映射反汇编、重新编译，再对照回转后的全部指令和常量文本。设备目录始终来自官方 Bundle 原字节。

## 调用与资源边界

```lua
local solver = require("OfflineArenaSolver").new({read_module = readVerifiedTextAsset, clock = monotonicSeconds})
local task = solver.start(initData)
local state = task.step({maxSteps = 32, maxSeconds = 0.01})
```

`start` 固定一份纯值输入快照。`step` 返回 `pending`、`complete`、`failed` 或 `cancelled`，并附 `stats` 及可用的 `result` 或 `error`。`cancel(reason)` 在下一安全边界终止未完成任务。控制器已有任务时，新任务返回 `failed`。旧终态可重复读取，调用方修改返回表对原终态无影响。每次任务使用新环境，预加载、战斗帧错误和取消均能释放该环境。

代码只向原模块提供自指 `_G`、选定标准库函数和独立的标准库表、私有 `require`、`package.loaded`、单调时钟。战斗随机数来自显式 `randomSeeds` 向量。纯值边界限制深度、条目和字节，保留 Lua int64 表示。实体 UID 必须有限、唯一并避开原网格低位范围。求解器在原登记前检查实际碰撞，上层竞技适配仍按原布阵规则检查站位和拥有关系。

批预算设置原更新次数与单调时间，在一次完整原 `UpdateProcess` 前后让出。初始化、原始模块读取和解码、清理及最长更新耗时都记录在 `stats`。初始化和单次原更新可能超出时间预算。冻结竞技 5400 帧和 9000 次更新工作守卫超限时明确失败。

## 验证结果

### 失败测试

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-red tests/test_offline_arena_solver_lua.py::test_arena_input_and_cancellation_boundary tests/test_arena_runtime_assets.py
```

普通沙箱启动本机 Lua 返回 Windows `WinError 623`。受控重跑同一命令，`3 failed in 0.42s`，对应生产 `OfflineArenaSolver` 和 `tools.arena_runtime_assets` 尚不存在。带建筑和大印章等配置的补充测试先重现未知图鉴 ID 被原逻辑作为阈值继续运行，之后加入原配置 ID 校验并通过。

### 聚焦回归

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-focused tests/test_arena_runtime_assets.py tests/test_offline_arena_solver_lua.py tests/test_offline_loader_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py
```

`86 passed in 78.01s (0:01:18)`。

### 标准全量回归

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-full
```

`402 passed in 202.47s (0:03:22)`。暂存补丁通过 `git diff --cached --check`。

### 原模块胜负与协议

| 双方等级 | 原战果 | 帧数 | 左右伤害 | 更新次数 | 批数 |
| --- | --- | ---: | ---: | ---: | ---: |
| 40 / 1 | 胜 | 1,271 | 5,055 / 2,377 | 1,272 | 42 |
| 1 / 40 | 负 | 1,270 | 2,365 / 5,055 | 1,271 | 42 |

两例均有 4 + 4 角色状态、8 个单位记录、4 条全局总攻记录。原未替换 `BattleControl.Start` 的同步输出与逐批输出完整字段一致。一个控制器内胜负胜、独立控制器同输入、按步数与按时钟切批亦一致。原协议 `BattleCompleteData` 经现有宿主 protobuf 辅助工具往返，超过 `2^53` 的 `seqId`、账号 UIN、原输入 UID 和原记录 UID 保持精确。两份宿主编码分别为 9,721 字节。

带建筑、徽章组、印章和大印章、图鉴和藏品的阵容跑过原路径，其中建筑实际加载了 `BaseMonsterPart2999`。已核对输入、副本结果、活跃全局、`package.loaded`、标准库和宿主 RNG。坏类型、非法 UID、未知配置、缺字节、拒绝文本、坏 ABI、原帧错误、工作守卫、取消和重开均有回归断言。

同一设备诊断调用器在宿主回转件上通过，输出 `ARENA_NATIVE_RUNNER_HOST_OK`。该次初始化分别为 109/137 ms，最长单次更新 27/20 ms，清理各约 1 ms。数值来自该次宿主采样，设备性能按原 APK 实测记录。

## 原 APK 诊断入口

在原客户端完成 codec 初始化且主城稳定时，用测试专用隔离路径加载 `tests/lua/offline_arena_native_runner.lua`。`lua_dir` 包含 `OfflineArenaSolver.lua`、`OfflineArenaModules.lua` 和现有 `OfflineBattleFixture.lua`，`asset_dir` 指向上方导出的 `134405862109014364`。调用器由现有诊断调度在每次更新执行 `runner.step()`，读取非 `pending` 的终态并移除诊断调度。

```lua
local runner = dofile(probePath)({
  lua_dir = probeLuaDir,
  asset_dir = rawVersionDir,
  clock = function() return CS.UnityEngine.Time.realtimeSinceStartupAsDouble end,
  codec = package.loaded.pb,
})
-- 每次诊断更新调用 runner.step()。
-- runner.result(1) 和 runner.result(2) 分别返回完整胜负结果和实际 codec 字节。
```

调用器只读取活跃全局和包缓存快照，检查原 codec 对 int64 的往返并返回分批测量。测试调度、样本文件和游戏进程由主会话管理。
