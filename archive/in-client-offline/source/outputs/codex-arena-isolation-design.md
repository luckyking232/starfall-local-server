# 荣耀之地原 PvP 求解隔离设计

## 结论

首选在游戏现有 Lua VM 中，用 `load(冻结模块字节, chunkName, "b", env)` 建立独立 `_ENV`，并提供私有 `require`、配置缓存和明确的原业务数据输入。主客户端照常使用自己的 `BattleMgr`、`BattleData`、`BattleScene`、网络和窗口。宿主已用 66 个冻结模块完成隔离和逐帧调度实证。APK 首次验证接收的是经过宿主规范化的提取件，原生解析以 `format mismatch` 拒绝。官方 Bundle 中逐字节读取的 TextAsset 已取出，其文件头与 APK 解析器吻合。第二次 APK 实测已用这两份原始载荷通过二进制环境绑定。全闭包求解与原播放仍待设备验收。

`XLua.LuaEnv` 是可调查的备选。原 APK 两个 ABI 的 `libxlua.so` 确有独立 Lua state 和加载接口，已有设备日志也曾进入 `XLua.LuaEnv.ThrowExceptionFromError`。这些证据只证明原生和托管部件存在，当前没有证据表明 C# 类型构造、`DoString` 或 `AddLoader` 从游戏 Lua 对外可用。可先验证同 VM 私有环境，无需修改原 APK、原生库或全局加载器。 [原竞技交互与协议](codex-arena-simulation-contracts.md)

## 原模块与依赖

| 边界 | 实际调用与隔离依据 |
|---|---|
| 入口和战斗全局 | 私域设置 `IsBattleServer=true,IsBattleTest=false` 后，依次执行原 `Util`、`GlobalConst`、私域 `TableData`、`MathUtil/NumberUtil/StringUtil`、`ActorScriptList`、`CardScriptList`、`BattleScriptList`。三个 ScriptList 使用进入时捕获的 `local require`，服务端分支跳过 `ActorService/CardService/BattleService`。`BattleMgr` 在模块初始化就锁定 `IsBattleServer`，再在 `InitLocalVar` 捕获它。主环境预加载的同名 table 和 closure 无法通过调用结束后恢复 `IsBattleServer` 来隔离。来源 `ActorScriptList.lua:1–6`，`CardScriptList.lua:1–7`，`BattleScriptList.lua:1–33`，`BattleMgr.lua:1–48,96–107`。 |
| 私有全局与包缓存 | 原 `TableData` 同时写 `_G[配置名]`、私有闭包中的缓存和 `package.loaded`。原 `Util` 写 `table.getMaxKey`、`table.contain`、`string` 扩展和日志函数。私域元表不得回退到主 `_G`。复制少量标准函数及标准库表，使用私有 `package.loaded` 并让私域 `_G` 自指。原配置由私有 loader 在白名单内惰性加载。若线上包具有 `step/minId/maxId` 分片表，原战斗服假定表已合并，可沿用 `headless_compat` 的私有按需合并机制并验证错误处理；本次五个常用大表的冻结文件有完整 base 表，实测无分片文件调用。来源 `TableData.lua:1–64`，`Util.lua:1–70,214–286`，既有 `E:/134340933651834334/dist/StarfallBattleSolver_Fio_20261031/solver/runtime/headless_compat.lua`。 |
| 能力使用 | 运行时以白名单传基本函数、私有浅复制标准库和 `os.clock`。探针不可见 `CS,UIMgr,Net,FileManager,UpdateManager,LoginData,Application,io,debug,collectgarbage`。原 `BattleActionDisplay.InitLocalVar` 和 `Util` 有可选 `CS` 探测，`BattleControl.Init` 有可选 `Time` 探测，nil 分支可运行。原 `BattleRecord` 调试记录默认关闭，普通结算照常生成协议统计。私域 loader 可从受控边界读字节，私域代码只获得 `require(name)`。来源 `BattleActionDisplay.lua:250–256`，`BattleControl.lua:15–31,37–58,241–281,446–474,550–562`，`BattleRecord.lua:1–25,150–155`，`Util.lua:217–219,258–286`。 |
| RNG 和数值 | `BattleData` 模块闭包持有各随机游标，使用输入的 `randomSeeds[]`，无种子时才调用宿主会共享状态的 `math.random`。提供非空有序种子，私域对 `math.random/randomseed` 设报错守卫，实测触发零次。显示还有随机动效分支，后续在未触及的场景或角色出现随机调用，先查该原分支再补运行契约。阵容和协议数据以无元表、native 对象或函数的纯 Lua 值深拷贝入出，数值 UID 保持有符号 int64。来源 `BattleData.lua:399–409,617–650`，`BattleActionDisplay.lua:543,730`，`BattleUnit.lua:1635,2411–2418,3974`。 |
| 补充配置 | 66 个模块是四卡无特殊养成的实际读取集。带真实物品、图鉴、印章和徽章的场景还用 `BaseItem/BaseCardHandBookGrow/BaseSeal/BaseSealBigLevelUp/BaseSealBigQualityUp/BaseSealBigAddUp/BaseBadgeSuit` 等；打其它图还需 buff。按场景与内容索引补闭包和宿主/实机验收。缺失模块或配置应释放挑战等待并保持事务未结算。来源 `CardData.lua:231,428,518–591`，`BattleUnit.lua:937`。 |

独立 `_ENV` 隔离 Lua 全局表、模块 upvalue 和私有配置实例。同一 VM 的 GC、注册表、原生 VM 状态和字符串元表仍共享。这里执行受控冻结原模块，白名单代码不能得到 `debug`、C 函数 loader、完整 `os/io`、主存档或原客户端对象，也不能操作字符串元表或共享标准函数的状态。日志适配器只接收简单诊断，返回值只放纯协议数据。探针验证的是业务隔离。

## 字节取得与 LuaEnv 选择

- **首选官方 TextAsset 原字节。** 三种字节需明确分开。Bundle 内原始字节签名后直接跟 `00`。现有 `outputs/game-code-134405` 是为了宿主工具而补入 `54` 的派生提取件，再映射 opcode 后才是标准 Lua 5.4 回转件。后两种只供宿主。设备诊断使用下面两份直接读自 Bundle 的原字节，以显式 `"b",env` 读取并校验语义。若成功，从带 SHA-256 白名单的内容源加载需要的模块，避免每次战斗重新解析目录。来源 `tools/extract_lua_bundle.py:25–31`，`patches/offline.lua:43–78`。 [两模块来源和原始哈希](../build/codex-arena-isolation-research/native-raw/provenance.json)
- **原搜索器需先核实。** 冻结 Lua 未找到安装 `package.searchers` 的代码证据。根可在诊断中识别搜索器返回的是原 Lua chunk、带 C 或共享服务 upvalue 的包装器，还是错误文本。只有新获取、可验证为原始模块入口、无共享 upvalue 的纯 Lua chunk，才可尝试同 VM `string.dump` + `load(...,"b",env)`，再核对语义和宿主缓存。普通 `require` 会执行原模块并写活跃注册表缓存。用 `debug.setupvalue` 改现用函数或重写主加载器会影响活跃模块。
- **独立 XLua VM 只作备选。** 从官方 APK ZIP 读 arm64-v8a 与 armeabi-v7a 的动态符号表，两个 ABI 都导出 `luaL_newstate,lua_newstate,lua_close,lua_load,luaL_loadbufferx,xluaL_loadbuffer,lua_setupvalue,lua_dump,lua_newthread,lua_resume,lua_yieldk,lua_sethook,luaopen_xlua`。这些是 ELF 导出，当前 Lua 中的 managed bridge 仍需核证。APK 元数据文件头为 `94437212...`，静态词项检查未找到 `LuaEnvWrap` 等桥接信息，无法据此判定裁剪。若首选路径失败，根可在隔离诊断中确认托管类型、无参构造和所需执行方法是否真正可用，再用纯标量或序列化字节跨边界，并在释放其 LuaFunction/LuaTable 引用后 Dispose。仅 `CS.XLua.LuaEnv` 查找成功、日志出现类名或存在原生 state 符号，均不足以认定可用。现阶段不依赖原生桥、C# 反射配置或 APK 改造。已有原设备日志锚点 `build/device-gacha-after-notify-logcat.txt:206–207`。

## 分批求解与业务边界

1. **构造。** 分离纯 `BattleInitData` 构造与求解任务。当前存档的真实卡和配置先校验；以冻结后的快照、稳定序列、对手、双方卡状态及种子为任务输入。求解环境只见这一份副本，原 `BattleMgr.InitBattle({initData=...},true,false)` 仍执行。相同私域一次只允许一个活动任务，异常或取消后丢弃脏私域，正常结束调用私域清理并取走一次 `MessageSendToGameServer`。
2. **让出 UI。** 现有 `OfflineBootstrap.lua:876–890` 的无缓存支路在 `LeanTween.delayedCall` 前同步调用 `buildResponse`，只延迟最终派发会保留阻塞。专门为场景 5 的 1503 接入原等待序列和一个有界任务。私域只替换 `BattleControl.Start` 的调度层，先调用原 `BattleScene.DealPreBattle`，随后逐次调用原 `BattleControl.UpdateProcess` 直到原 `isOver`。选择、帧推进、自动爆裂、停表与 `win` 计算都留在冻结指令。Lua coroutine 在批次边界主动让出，每批以步骤数和时钟预算限制。若用 coroutine 专属指令 watchdog，应在 APK 上确认 `debug.sethook` 对目标线程可用，并核对主线程 hook。预热和大配置解码需单独测量，第一帧也可能超预算，不同卡阵与设备要实测。
3. **返回。** 原 `BattleControl.Stop` 写入私域 `MessageSendToGameServer`，取 `win` 与完整 `battleData`，校验 `seqId/sceneType/stageId/双方UIN/来源/次序` 并在主域编码。先验证结果和记录可编码，再在同槽一次提交真实结果、有限挑战配额和记录索引，最后由原 `LuaMsgDispatcher` 回复 101503。求解期间保留 pending key，可合并重试并保留原消息序列。切槽、窗口过期或明确取消时丢弃尚未完成的旧任务，未提交不消费。调度和快照加载失败走原等待器的可见失败。已经提交的回执可重复读，避免重复计算或写盘。
4. **不变式。** 在原客户端有挂起玩法时运行匿名探针，比较现场 `_G.BattleMgr/BattleData/BattleControl/BattleScene/BattleOperation/TableData/CardData`、`package.loaded`、主线程 hook、场景 UI 和正在使用的 `stageType/frame`。原 `BattleScene.Clear` 只能清私域。宿主探针会设置伪活跃哨兵，仅可在独立测试进程运行。

## 宿主实证

66 个实际读取的冻结模块，共 7,944,004 字节的宿主规范化提取件。用项目现有 unluac 和 opcode 映射回转成标准 Lua 5.4。回转再反汇编，剔除 opcode 映射声明和空行后，66 个模块的指令、常量和元数据文本逐项一致。最终运行的源码回退路径特意不存在，仅协议枚举由多行协议提取。匿名双方各 4 卡取 `BaseArenaLevel[50300101]` 及其镜像，地图 50301101、爆裂 1001、独立高位卡 UID，种子取既有战斗夹具的种子向量。探针未使用 `solver_control`、`isTestBalance` 或手设胜负。

| 对照 | 结果 |
|---|---|
| 原同步，双方等级 40:1 / 1:40 | 1271 帧胜、左右伤害 5055/2377；1270 帧负、2365/5055。各 4+4 队伍状态、8 条单位记录、4 条全局爆裂事件。 |
| 同一私域胜→负→同输入再胜，以及另一私域同输入 | 整个结果按键规范化后逐字段一致，输入不变。测试主全局哨兵引用和字段、宿主 RNG 序列、`package.loaded`、`math/table/string/utf8` 所有成员不变。 |
| 私域逐帧批次（最多 32 步或约 10 ms 检查一次） | 胜局 1272 次 UpdateProcess、40 次恢复、最长推进切片约 8 ms；负局 1271 次、41 次恢复、最长约 11 ms。两场完整返回与各自原同步结果逐字段一致。UpdateProcess 总次数包含原开战前处理。单帧可越过批次时钟阈值，耗时只反映 Windows 宿主。 |
| 原生 ABI 探针脚本自验 | 标准宿主 Lua 与宿主回转件上，两模块语义及主全局快照通过。APK 首轮宿主规范化件加载失败，第二轮保留原字节的两个模块均通过。 |

留存 [宿主规范化件 SHA-256 清单](../build/codex-arena-isolation-research/observed-raw-modules.sha256.txt)、[隔离宿主脚本](../build/codex-arena-isolation-research/probe.lua)、[回转和枚举脚本](../build/codex-arena-isolation-research/prepare.py)、[最小 ABI 探针](../build/codex-arena-isolation-research/native-abi-probe.lua)。生成完整样本可取清单第三列的模块名去掉 `.lua`，交给 `prepare.py`；将 `probe.lua` 的最后一个参数指向不存在的目录验明零文本回退。

## APK 首轮失败与原始输入复验

设备首轮已观察到 `_VERSION="Lua 6.6"`，409 B 的 `BaseArenaLevel.lua` 在 `load(bytes,name,"b",env)` 返回 `bad binary format (format mismatch)`。文本环境绑定成功，主全局、主缓存、整个存档字节和原顶层窗口保持相同。这一轮未进入原竞技模块执行，也未证明二进制 `_ENV` 绑定。记录据根报告的原设备日志摘要。

现已对 134405 两份冻结官方 Bundle 核原清单 MD5 和字节数，直接用 `script_from_value(asset.m_Script)` 读取并写入独立诊断目录。原始输入未改 header、opcode 或内容。比较结果表明，宿主提取件只比真正 TextAsset 在四字节签名后多一个 `54`。

| 模块 | Bundle MD5 | 直接读取字节和 SHA-256 | 前一输入 |
|---|---|---|---|
| `BaseArenaLevel.lua` | `904ee34c766c4bfeb496b9ebe55a1571` | 408 B，`1476c16eec60d67fb20a6c7bf76ce9f93df0eb504ce4d5770f7049a18251d0bb` | 409 B，`5c8eecb638fa4e7e3fb748da36d5b1e80ae0f526ddc40cc73d2bc34e0defd8d1` |
| `BattleMgr.lua` | `a3823a6ad7a5012068c80df2e86ebe11` | 5664 B，`c89cabfeb64260b256fb4d0651fc3741d3cb222d5e8af183017c5a11b5ccef6a` | 5665 B，`50cb91e2cd533a3b22861f9dbc53d39bd74a846cc27c88341405e7b2af0a6bcf` |

原 APK arm64-v8a `libxlua.so` 的二进制头解析器，完成 Lua 签名最后三个字符核对后，在 `0x44dec–0x44e2c` 读取下一个字节并要求为零。非零进入 `0x45054`，由 `0x45058` 引用原错误文案 `format mismatch`。正常分支 `0x44e30–0x44e58` 继续核对 6 字节数据标记，其后依次校验 4/8/8 的尺寸、整数与浮点检查常量。实际两份 TextAsset 均以 `1b4c75610019930d0a1a0a0408087856` 起头，规范化输入则以 `1b4c7561540019930d0a1a0a04080878` 起头。库也确含显示字符串 `Lua 6.6`。因此首次失败来自 header 格式检查，发生在绑定和执行竞技模块之前。

第二轮设备复验沿同一探针，改用物理 TextAsset 原字节。进程报告 Lua 6.6，408 B 的 `BaseArenaLevel`、5664 B 的 `BattleMgr` 均为 `status=ok`，包括原配置值和 battle-server 分支的语义核验。`textEnv/liveGlobals/wholeProfileBytes/originalTop` 全为 true，约 2.58 ms，使用原生产 Net。该实测由根执行并报告，覆盖两模块原始二进制加载、执行与环境绑定。全闭包实际对局、原 protobuf 和首播/回放还需在 APK 上完成。

宿主已验证的 66 个模块亦已按原 Bundle 内容独立提取。共 7,943,938 B，每个文件都保留实际 TextAsset 字节。每个 Native SHA-256、对应 host SHA-256、源 Bundle MD5 和头部记录在清单中。Lua 类型/协议枚举由载入方按设计提供，该目录只含本次观测闭包识别出的原模块，不含额外养成分支覆盖证明。 [设备闭包清单](../build/codex-arena-isolation-research/native-raw-closure/provenance.json) · [直接提取脚本](../build/codex-arena-isolation-research/extract_native_closure.py)

如果后续其它原始模块加载失败，可比较当前 VM 用纯文本构造无业务副作用 Lua chunk 的 `string.dump` 头部与同进程 `load(...,"b",env)` 的结果。原 `package.searchers` 检查作为独立对照，先只拿返回值、类型、`debug.getinfo` 与 upvalue 名称和数量，不执行返回的模块。只有 fresh Lua 模块且无额外 upvalue，才把 `string.dump` 的产物绑到私域并用两个小模块的值验证。无法证明返回的是原模块入口、或需要共享 upvalue 时，记录哪个层拒绝，不尝试修改活跃函数或手工改头。

## APK 验收步骤

1. **两模块 ABI。** 在官方 Android 原客户端运行时，经测试专用外置路径加入 `native-raw` 下直接保留的 `BaseArenaLevel.lua`（408 B）和 `BattleMgr.lua`（5664 B），核对 SHA。路径指向直接从 Bundle 读取的副本。诊断载入 [native-abi-probe.lua](../build/codex-arena-isolation-research/native-abi-probe.lua)，只把该目录传给返回的函数。预期 `test=arena-private-abi,textEnv=true,modules.BaseArenaLevel.status=ok,modules.BattleMgr.status=ok,liveGlobalsUnchanged=true`，同时实际读取 50300101 原值、`BattleMgr.isBattleServer=true` 和 `InitBattle` 类型。记录进程 ABI、`_VERSION`、加载状态和耗时。成功才升级全闭包。若 `load` 拒绝原字节或模块语义不合，先调查原搜索器能否给出可再隔离的纯 Lua chunk。
2. **全闭包求解。** 冷启动到原主城，在隔离输入构造器中复制 4v4 匿名夹具，输入使用已证 map、seed、UIN 与双方卡等级，运行同样两场。输出汇总首尾状态、场景、帧数、伤害、两队计数、全局爆裂数、完整协议载荷哈希、模块数量、CPU/墙钟时间、每批/单帧最大时长及内存峰值。确认复制和原 codec 往返里的 64 位整数和宿主一致，原主全局及已有 battle/UI snapshot 没被改动。再以相同隔离槽经原 `BattleService` 实点至少一胜一负，对照首播、回放及每场是否出现异常报告。启用用户全阵容前补齐带建筑、支持、印章或加成与最长战斗样本。
3. **取消和退回。** 用相同任务调度模拟缺配置、二进制加载失败、计算超预算、原窗口关闭或换槽、相同序列重送及原回包迟到，验证一次或零次提交、原等待窗能退出，且不会把半成品推进当前原战斗。设备交根安排。本轮未修改生产模块、STATE、SDD 或冻结资源。
