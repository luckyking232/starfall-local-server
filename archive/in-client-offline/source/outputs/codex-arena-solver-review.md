# 荣耀之地原战斗隔离求解 Task 1 独立复审

## 修复复审

**Approved。** 规格和代码质量复审通过，初评 P1 和 P2 已关闭。修订范围为 `9b34514736cbbecc6a7539d8d90bcfee59663771` 到 `e608c337b335c7a2bfabae6f3fe11d72d90062ce`，含实现 `5e58601ffa572e801891cdc67230bd84d243a12f`。检查了固定的四文件增量及原模块登记、查表调用点。本次未发现新增的可复现问题。

- **P1 已关闭。** `patches/lua/OfflineArenaSolver.lua:232` 让冻结构造器先生成原 UID，再按原 `GetUnitByUid` 的数值边界检查 `uid >= 10000` 是否已占用。判断依据是原构造结果的 UID，与输入 `isGrid` 无关。原图格调用走低位，原实体在构造器返回后才登记到 `_unitByUid`。碰撞在原登记之前中止，原计数、召唤、策略和帧顺序由冻结逻辑处理。旧反例 `10000204` 在第 1 帧返回 `failed`、结果为空，失败后可重新完成对局。高 UID 对照仍原胜、1034 帧、7327 / 2742，完整战果与原同步相等。原无召唤阵容可继续使用 `110009`，与原同步完整输出相等。独立邻例 `10000224` 同样在第 1 帧拒绝 `110009` 重号，合法对照仍原胜、1054 帧且同步全字段相等。无重号的网格边界 `10000` 也通过原同步对照。
- **P2 已关闭。** `patches/lua/OfflineArenaSolver.lua:175` 从私有 `BaseSealJob` 查原职业和大印章 ID，四段十进制字段逐项校验，非全零成长按原三位子索引查询三张子表。职业 `999`、`3`、缺段、非整数、跨职业索引和缺少实际子键均失败。复跑中确认 `1:1001:0:0` 会在原公式中命中下一职业实际存在的 `21180002001`，新校验在查错行前拒绝。1、2、4、5 的全零占位及有效成长与原同步完整输出相等。独立右队单卡邻例覆盖正常成长、未知职业、跨职业和缺少增幅行，失败均在第 0 帧，控制器随后正常求解。

### 修复复审验证

- 固定增量 `git diff --check` 通过。工作区被审 `OfflineArenaSolver.lua` 对象为 `563647745ba599f9c34a4c8eabe5565c97e364a8`，与修订 HEAD 中的一致。
- 宿主定向复跑修订的两个专项 `uid-collision` 和 `seal-validation`，并运行独立的 `build/pytest-arena-solver-fix-review-probe/adjacent.lua`。三者分别输出 `ARENA_SOLVER_UID_COLLISION_OK`、`ARENA_SOLVER_SEAL_VALIDATION_OK`、`REVIEW_FIX_NEIGHBORS_OK`。用复用的冻结原字节回转目录，依本机 Lua 已知权限边界受控执行。
- 实现报告记录聚焦 88 通过、标准全量 404 通过，零跳过。独立复审仅运行上述专项。

⚠ 候选完整原 APK 求解、原生 codec 和设备帧间隔仍由主会话验收。此前 APK 证据只覆盖两份原物理模块。本复审未操作设备，Task 2 的竞技 RPC 与首播仍在后续范围。

## 初评记录

**Needs fixes。** 审查范围为 `e3563c5050b3dc4ea6510c9d488b9c9e88919cb6` 到 `9b34514736cbbecc6a7539d8d90bcfee59663771`，含实现 `10aa4a04a06d12244726f52a5060217b038a5044` 和实施报告。两个缺口均由宿主中的冻结原模块重现。

## 阻断问题

### P1 初始 UID 可以覆盖原召唤单位的 UID 并改变胜负

`patches/lua/OfflineArenaSolver.lua:63` 对初始 UID 只校验精确正整数、至少 10000、输入内唯一。冻结模块在 `outputs/game-source-134405/BattleScene.lua:368` 从 10000 开始计数，`BattleScene.lua:699` 先自增，`BattleUnit.lua:408` 向没有显式 UID 的召唤加 100000，随后 `BattleScene.lua:707` 直接写入 `_unitByUid[unit.uid]`。原寻址从该表读取，两个单位仍留在活跃列表。调用方得到的是可正常结算的 `complete`。

用冻结 50301101 图、双方各四卡 40 级、相同原种子。左队首卡为 `10000204`，使用原时装和技能 `41012204` 一级。右队首卡为 `10000101`，两局只改它的 UID。

| 右首 UID | 原登记 | 原胜负 | 帧数 | 左右伤害 |
| --- | --- | --- | ---: | ---: |
| 固定高位 UID | 第 1 帧召唤 `2081` 登记建筑 `13000031`，UID `110009` | 胜 | 1034 | 7327 / 2742 |
| `110009` | 第 1 帧出现两个 UID `110009`，查同一 UID 返回召唤建筑 | 负 | 2508 | 4242 / 7950 |

使用 `10000224` 的第二个原召唤阵容也重现覆盖，帧数从 1054 变为 2556。`10000194` 在第 777 帧重现同类覆盖。复现读取候选生产代码和原字节回转件，宿主 `debug.getupvalue` 仅在步骤结束后观察私有场景。新增的 `BaseMonsterPart500` 单独从官方 8442 B 物理 TextAsset 回转，1629 行反汇编文本逐行一致。

Task 1 应当拒绝实际重号并以 `failed` 结束，保留原始 UID 生成、原技能、伤害和寻址语义。私域登记时可以检查即将登记的原 UID 是否已被占用。用带召唤的冻结阵容验证合法 UID 对照仍保留原战果，碰撞用例没有结果且控制器能重新开局。

### P2 不存在的大印章配置可静默进入完整战果

`patches/lua/OfflineArenaSolver.lua:173` 校验小印章、藏品、徽章组和图鉴 ID，未检查 `sealBigAttrs`。原 `outputs/game-source-134405/CardData.lua:494` 解析 `job:level:quality:addUpLevel`，在匹配当前卡的职业后才进入大印章行查表。当前四个正式大印章职业来自冻结 `BaseSealJob.lua:1`，分别为 1、2、4、5。`patches/lua/OfflineSeals.lua:4` 的归档边界也使用这四行，空状态的等级、品质、累加等级为 0。

将 `actorLeft.sealBigAttrs` 设为 `{ "999:1:0:0" }`。40:40、首卡 `10000116` 的冻结原模块仍返回 `complete`，1649 帧、7327 / 4360，与空列表对照相同。未知职业没有配置且被静默跳过。现有修饰项测试还写入了 `"3:1:0:0"`，冻结 `BaseSealJob` 没有该职业，绿测掩盖了这一输入。Task 1 的缺配置应明确失败。校验可使用原职业配置和原 `CardData` 的行键计算，并保留原已支持的空状态。

## 隔离与调度核对

- 私有 `_G` 自指且无元表回退，`require` 仅加载索引中由调用方交付的二进制模块。`TableData` 的表缓存、分片合并、模块和 `package.loaded` 均在独立任务环境中。两处分片实测覆盖建筑 `BaseMonsterPart2999` 的实现证据和本次召唤 `BaseMonsterPart500`。原生 VM 与宿主回转件有明确分界。
- 同一 VM 的字符串方法表由宿主共享。冻结闭包内明确使用字符串方法的路径出现在 `Util.string.trim`、`StringUtil.enc/dec` 和 `MathUtil.FormatDecimal`，未发现原竞技求解路径调用它们或修改宿主字符串元表、操作共享标准函数状态。`Util` 的标准库扩展写入私有表。`math.random/randomseed` 在私域显式拒绝，冻结路径消费由输入提供的种子。没有将共享的 VM 机制当成已触发的泄漏。
- 测试边界拒绝函数、元表、循环、非有限数、低位和重复 UID，保留整数类型。失败、取消和旧终态不会推进后继任务。两个控制器交替按批更新仍得到 1271 帧原胜、1270 帧原负，分别执行 1272、1271 次原更新。带故障和单帧超预算用例保持原帧边界，初始化超预算时在首帧前返回。完整字段同步/分批相等及宿主协议 int64 往返有实施报告和对应测试支持。
- 原 `Start` 的替换保持 `DealPreBattle` 和后续 `UpdateProcess`。源代码只从 `MessageSendToGameServer` 取得战果，更新次数或帧数守卫超限走 `failed`。资产工具先验证冻结包大小与 MD5，再原样读取 `m_Script`，检查产物冲突和模块来源。独立资产回归覆盖路径穿越、重复模块名、现有不同文件及无效冻结包。

## 独立验证

- 固定提交范围 `git diff --check` 通过。候选求解器文件对象与被审提交相同，均为 `b0a330d7331a7c8e0dbc9b1207f359219426618c`。
- `python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-solver-review-assets tests/test_arena_runtime_assets.py` → `4 passed in 5.20s`。
- 受控启动 Lua 的定向回归输出 `ARENA_SOLVER_BOUNDARY_OK`、`ARENA_SOLVER_RECOVERY_OK`、`REVIEW_INTERLEAVED_OK 1272 1271`。普通沙箱启动同一可执行文件返回 `WinError 623`。
- 原 50301101 场景 40:1 复跑为 1271 帧胜，5055 / 2377。定向拓展 50301102、50301103、50301104，均得到原胜并分别运行 1346、1401、1416 帧。
- 复现探针位于 `build/pytest-arena-solver-review-probe/`，其中 `summon-complete.lua` 包含 P1，`summon.lua` 包含 P2。复用原实现聚焦回归的宿主模块，仅额外回转 `BaseMonsterPart500`。本次未重跑标准全量。原实施报告记录聚焦 86 通过、全量 402 通过。

⚠ 宿主回转验证覆盖 Lua 5.4。普通 shell 中已有 APK 原生 Lua 对两份物理模块 `BaseArenaLevel`、`BattleMgr` 的加载及语义证据。候选完整原 APK 求解、原 native codec、实际更新性能仍待主会话验收。原竞技 RPC、队伍持久化和 UI 首播属于后续任务。本次未操作设备或改动生产文件。
