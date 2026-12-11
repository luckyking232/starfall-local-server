# 原版招募出卡暂挂独立复审

首轮审查提交 `f8dcb2ff9dc81537a33866ce2afeb3deec2845cb`，基线 `ea1fc88`。规格结论为**未完全符合**，质量结论为 **Changes Requested**。新结算、只读查询与格式完整的旧回执符合任务要求。旧回执的成功判定仍会放过件数非零、内容为空的掉落实例。

## Critical

无。

## Important

- **空掉落实例能作为旧成功回执交给原客户端。** `OfflineGacha.lua:39` 以 `#result.drops > 0` 判断成功。针对同键预存 `result = {drops = {{}}, poolInfo = {}, poolId = 24000002}`，Lua 5.4 实测 handler 返回该结果，返回值没有 `_offlineDisabledReason`。`OfflineBootstrap.lua:709` 随后进入成功分支，按 `retCode=0` 封装。把同一返回值交给原 `LotteryService.DoGachaRsp`，在 `LotteryService.lua:48` 因 `item` 为空抛错。`drops = {}` 已会被拒绝。该反例针对不完整或损坏的旧回执。建议在成功前只检查历史真实掉落必有的字段，并用原 Net 链路覆盖无效回执。同时保留同键优先级和有效旧回执原值，允许池关闭、模式缺失和旧模型无法构造。 [回执入口](../patches/lua/OfflineGacha.lua#L32) · [成功响应](../patches/lua/OfflineBootstrap.lua#L709) · [原招募消费者](game-source-134405/LotteryService.lua#L45)

在仓库根目录执行以下最小反例。内存夹具直接调用真实处理器和原 `LotteryService`，模拟预存结果进入原消费者的情形。

```powershell
@'
package.path = "./patches/lua/?.lua;" .. package.path
local key = "gacha:DoGachaReq:17:44"
local mode, head = {gachaMode = 24001021}, {sequence = 44}
TableData = {GetConfig = function() return {} end}
local function replay(drops)
  local profile = {processed_transactions = {[key] = {
    result = {drops = drops, poolInfo = {}, poolId = 24000002},
  }}}
  local store = {load = function() return profile end}
  return require("OfflineGacha").new(store, 17).handlers.DoGachaReq(mode, head)
end
assert(replay({})._offlineDisabledReason)
local partial = replay({{}})
assert(not partial._offlineDisabledReason and #partial.drops == 1 and partial.drops[1].item == nil)
Net = {AddListener = function() end}
Proto = {MsgName = {}}
ProtoEnum = {TUPLE_TYPE = {CARD = 2}}
dofile("./outputs/game-source-134405/LotteryService.lua")
LotteryData = {Info = {}}
local ok, err = pcall(LotteryService.DoGachaRsp, partial)
assert(not ok and err:find("local 'item'", 1, true), tostring(err))
print(err)
'@ | python -I -B -c 'import subprocess, sys; subprocess.run([sys.argv[1], "-"], input=sys.stdin.buffer.read(), check=True, timeout=8)' 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe'
```

## Minor

无。

## 规格核对

- **新请求与原协议。** 三类读或重放请求的前置体力同步都被跳过。新有效招募在查验事务键和模式存在性后直接暂挂，旧卡池建模、日界、成本、RNG、发卡和历史追加均已退出路径。拒绝保留原 `110502` 与原 sequence，`retCode=-1000` 并经原错误流程显示“招募出卡分配待核对，暂挂”。请求体或未知模式仍明确失败。拒绝分支没有成功回包缓存同步或新卡通知。 [请求处理器](../patches/lua/OfflineGacha.lua#L32) · [原路由响应](../patches/lua/OfflineBootstrap.lua#L679)
- **旧状态和缓存。** 回执存在时以槽内 `gacha:DoGachaReq:<session>:<sequence>` 为索引，在模式和卡池判断之前读取。原 Net 可达路径沿用原序号计数与重发序号，存档加载副本保留历史回执、保底计数、模拟标签和 RNG。已存卡缺运行时缓存才按原 UID 发 `401` 补齐卡和时装缓存，重复请求使用原等待器与现有卡缓存去重。源代码没有新发卡或落盘路径，也没有生产研究开关。 [槽与事务](../patches/lua/OfflineBootstrap.lua#L117) · [存档只读副本](../patches/lua/OfflineProfile.lua#L204) · [原 UID 通知](../patches/lua/OfflineBootstrap.lua#L633)
- **池快照、概率和记录。** 原归档优先级、dirty 本地值及合法空池仍由原快照函数决定。归档原始 protobuf 字节继续直接封包，概率由原窗口和配置展示。记录按请求键读取存档副本，保留共享组内真实池号、顺序、时间和 64 位 UID。删除的函数只参与旧生产招募模拟，无只读建模消费者。覆盖台账三条路由仍在，`DoGachaReq` 改为 `implemented_partial`。 [池快照](../patches/lua/OfflineBootstrap.lua#L222) · [原概率窗口](game-source-134405/LotteryProbabilityWindow.lua) · [记录查询](../patches/lua/OfflineGacha.lua#L56) · [覆盖台账](codex-rpc-coverage-current.json#L855)

## 验证范围

复审检查了任务说明、实施报告、对应差异、关键生产入口和原客户端消费者。`git diff --check ea1fc88 f8dcb2f` 无输出且退出码为 0。报告记载的聚焦 81 项和完整 307 项由实施者执行，本次独立复审只补跑上述 Lua 5.4 最小反例。磁盘断言覆盖存档主文件和备份、revision、事务数、持久 RNG 及相关同步调用。现有诊断 trace 继续记录请求。宿主测试的适配器按原 `Proto.Schema` 对有限字段编码和解码 protobuf 字节，使用原 Lua `Net`、`MsgWaiter`、`LotteryService` 与卡通知消费者。APK 原生 pb、真实窗口提示稳定帧与触控由后续设备验收确认。 [任务说明](../docs/superpowers/plans/2026-12-08-gacha-original-evidence-boundary-task.md) · [实施报告](codex-gacha-original-evidence-boundary-report.md) · [宿主适配器](../tests/lua/offline_gacha_wire_test.lua#L1)

## 二审 `9f394241fbac743f2deaa0ef1a801e86c0a38415`

规格结论仍为**未完全符合**，质量结论为 **Changes Requested**。原样例 `drops={{}}`、后一条空掉落、未知角色和无效卡元组均已整笔拒绝。新的预检覆盖每条历史掉落的卡元组，并在任何通知前完成。已关闭卡池、当前模式缺失、原卡池模型无法构造的有效回执仍可按原值恢复，重复出卡转换的 `isNew`、原物品、数量和 64 位 UID 保留。 [新预检](../patches/lua/OfflineGacha.lua#L26) · [回执优先](../patches/lua/OfflineGacha.lua#L55) · [重复转换验收](../tests/lua/offline_gacha_wire_test.lua#L424)

### Critical

无。

### Important

- **损坏的回执仍可先发 `401`，随后中断响应编码或原演出。** `OfflineGacha.lua:26` 到该函数结束仅查掉落的 `item`，`OfflineBootstrap.lua:712` 在 `OfflineBootstrap.lua:747` 编码成功消息正文前补运行时缓存。基于既有宿主夹具只在内存替换两组结果，真实原 `Net`、`MsgWaiter`、`ActorService` 与原招募消费路径复现了两种后果。
  - 第一条为合法首次出卡，第二条卡元组也合法，唯第二条的 `changeItem={false}`。原 `ActorService` 收到 `401` 并刷新卡列表，有限 schema protobuf 适配器随后在 `offline_gacha_wire_test.lua:57` 因布尔值无法作为嵌套消息而抛错。普通 `110502` 未入队，等待器未收到答复。本例为宿主字节适配器的证据。
  - 保留首次出卡元组，只把回执 `poolId` 设为 `0`。原 `Net` 先处理 `401`，再处理 `110502/retCode=0`。启用原 `LotteryEffect`、仅替换 Unity 实例化与着色入口后，在 `LotteryEffect.lua:34` 因缺少该池的展示配置而抛错。

  应在补运行时缓存前完成可编码性检查，并拒绝从未可能是有效历史结果的非法池号。若需要读取演出配置，可单独校验原显示字段，保留旧池关闭、旧模式缺失和旧分配模型不可用时的回执优先级。回执校验失败沿原消息编号、序号和缺损提示返回 `-1000`。 [补缓存位置](../patches/lua/OfflineBootstrap.lua#L709) · [正文编码位置](../patches/lua/OfflineBootstrap.lua#L745) · [演出用池号](game-source-134405/LotteryEffect.lua#L24)

### Minor

无。

### 二审最小反例

在仓库根目录执行下列 PowerShell 代码可复现两个反例。夹具源文本只在进程内替换，测试存档写入 Python 临时目录。

```powershell
@'
local root, directory, probe = ".", assert(arg[1]), assert(arg[2])
local fixture = probe == "conversion" and "replay-corrupt-later-item" or "replay-new-cache"
arg = {root, "gacha-" .. fixture, directory}
local originalDofile = dofile
local function replaceOnce(contents, before, after)
  local first, last = assert(contents:find(before, 1, true))
  return contents:sub(1, first - 1) .. after .. contents:sub(last + 1)
end
dofile = function(path)
  if not path:match("offline_gacha_wire_test%.lua$") then return originalDofile(path) end
  local file = assert(io.open(path, "rb"))
  local test = file:read("*a")
  file:close()
  if probe == "conversion" then
    test = replaceOnce(test, "legacy.drops[2] = {}",
      "legacy.drops[2] = {item = tuple, changeItem = {false}, isNew = false}")
    test = replaceOnce(test, "elseif corruptReplay then", [[elseif corruptReplay then
    local ok, err = pcall(LotteryService.DoGachaReq, mode)
    assert(not ok and err:find("attempt to index a boolean", 1, true), tostring(err))
    eq(#responses, 1, "no ordinary response")
    eq(responses[1].head.cmd, 401, "notify before encoding failure")
    eq(cardChanges, 1, "original ActorService refreshed the card cache")
    eq(waiting, true, "the original waiter remains active")
    print(err)
    return
  elseif false then]])
  else
    test = replaceOnce(test, "  if replay then\n    profile.cardList",
      "  if replay then\n    legacy.poolId = 0\n    profile.cardList")
    test = replaceOnce(test, "  elseif replay then\n    if case", [[  elseif replay then
    ResourceManager = {Instantiate = function() return {} end}
    LuaUtil = {SetLotteryEffectGroup = function() end}
    dofile(source .. "LotteryEffect.lua")
    LotteryService.DoGachaReq(mode)
    local ok, err = pcall(flush)
    assert(not ok and err:find("LotteryEffect.lua:34:", 1, true), tostring(err))
    eq(#responses, 2, "notification and ordinary response")
    eq(responses[1].head.cmd, 401, "cache notification")
    eq(responses[2].head.retCode, 0, "incomplete receipt marked successful")
    print(err)
    return
  elseif false then
    if case]])
  end
  return assert(load(test, "@" .. path))()
end
dofile(root .. "/tests/lua/offline_bootstrap_test.lua")
'@ | python -I -B -c 'import subprocess, sys, tempfile; lua=sys.stdin.buffer.read(); d=tempfile.TemporaryDirectory(); [subprocess.run([sys.argv[1], "-", d.name, kind], input=lua, check=True, timeout=15) for kind in ("conversion", "pool")]; d.cleanup()' 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe'
```

### 二审验证

`git diff --check f8dcb2f 9f39424` 退出码为 0。独立运行旧回执、缺缓存、重复转换与损坏回执共 11 个针对用例，11 项通过，58 项未选择。额外两项内存替换反例均复现上述顺序。本次未重复完整测试。实施报告中独立记录聚焦 89 项和完整 315 项通过。设备原生 pb 与提示显示待独立验收。 [二审差异](codex-gacha-original-evidence-boundary-followup-review.diff) · [实施者测试记录](codex-gacha-original-evidence-boundary-report.md#L43)

## 三审 `92590d190747cddef7fba85974a2d9a496191faa`

规格结论为**未完全符合**，质量结论为 **Changes Requested**。上一轮的坏转换与非法池号反例已关闭。缺展示行的正池号、错误次数映射和损坏内部标志均在通知前以原 `110502`、sequence 和 `-1000` 拒绝，等待器释放。有效旧回执的普通响应正文、普通信封和可选通知先完成编码，后发 `401`，返回前置编码的原信封。一次重放只编一次正文与信封，重发仍由原等待器和卡缓存去重。已关闭池、模式已缺失和仅保留展示行而无法构造旧池模型时，格式完整的旧回执保持原值。重复转换及其缺省或 `0` 的物品 UID 继续按协议消费。 [回执校验](../patches/lua/OfflineGacha.lua#L36) · [预编码与缓存顺序](../patches/lua/OfflineBootstrap.lua#L714) · [闭池与模型缺失夹具](../tests/lua/offline_gacha_test.lua#L120)

### Critical

无。

### Important

- **掉落数组空孔后的损坏条目能被悄悄丢弃，整笔仍成功。** `OfflineGacha.lua:68` 仅校验 `1..#drops`，有孔的 Lua 表可能得到较短的长度，宿主编码和缓存收集同样按连续前缀遍历。把既有 `replay-corrupt-later-item` 夹具中的 `legacy.drops[2] = {}` 改为 `legacy.drops[3] = {}`，中间下标留空。真实 `OfflineProfile` 冷读确认第 1、3 条都在，第 2 条为空。原消息链路仍发 `401`，再发 `110502/retCode=0`，解码只剩第 1 条。存档内容保持不变，但发出了截断的旧回执并触发了缓存。应检查卡掉落列表连续完整及每个实际条目，像转换列表一样拒绝数组空孔，确保任何不完整条目都会在普通响应与通知前拒绝整笔。 [掉落校验](../patches/lua/OfflineGacha.lua#L65) · [存档 JSON 数组读取](game-source-134405/Json.lua#L74) · [原宿主夹具](../tests/lua/offline_gacha_wire_test.lua#L290)

### Minor

无。

### 三审验证

独立运行旧回执、缺缓存、重复转换、非法池号与损坏回执共 18 个针对用例，全部通过，57 项未选择。通过内存替换宿主夹具复现空孔反例，核对了冷读存档及两条实际响应。`git diff --check ea1fc88 92590d1` 退出码为 0。完整 321 项与聚焦 95 项为实施者的验证记录，本次未重复。宿主使用原 Lua 消费者及按原 schema 编解码有限覆盖字段的字节适配器。设备仍待独立验收。 [实施者测试](codex-gacha-original-evidence-boundary-report.md#L58)

## 最终复审 `a9e0258ab5e8dca0db5e0d7da96922cdf7602342`

规格**符合**，质量 **Approved**。

### Critical / Important / Minor

无。

### 稀疏掉落修正

主掉落和重复转换复用连续列表检查，按实际键遍历并检查项数与长度相等。遇到空孔，即使 Lua 的长度只取到连续前缀，也会因尾部实际键越界而整体失败。若 Lua 的长度包含尾部，项数校验仍会拦住空孔。只有通过连续性校验的列表才遍历每个卡元组。原回执前置顺序保持。 [连续列表校验](../patches/lua/OfflineGacha.lua#L36) · [历史掉落校验](../patches/lua/OfflineGacha.lua#L74)

新增宿主用例用真实 `OfflineProfile` 冷读确认第 1 条有效、第 2 条为空、第 3 条损坏。原消息链路只返回 `110502`、原序号和 `-1000`，显示历史回执不完整，等待器释放。没有 `401`、运行时卡或时装变更、演出、库存同步或存档写入，主档与备份逐字节相同。连续的有效旧回执照常重放。 [稀疏存档夹具](../tests/lua/offline_gacha_wire_test.lua#L292) · [冷读断言](../tests/lua/offline_gacha_wire_test.lua#L337) · [原链路拒绝断言](../tests/lua/offline_gacha_wire_test.lua#L427)

### 既有边界回归

新招募仍在费用、日界、RNG、发卡和记录变更前暂挂。三条招募路由均跳过独立体力写档，池快照保留归档和 dirty 本地优先级，记录保留原池号、顺序、时间和 UID。已关闭池、模式缺失、原模型无法构造的有效回执保持原值，另槽或另会话仍无法命中。坏转换、非法池号、缺显示配置、坏次数映射及空掉落仍在通知前拒绝。有效重放在补 `401` 之前只编码一次回复正文和信封，已有卡缓存不重复通知。重复转换保留原数量、物品、64 位 UID 与缺省 UID 的协议表现。 [回执键](../patches/lua/OfflineGacha.lua#L101) · [编码与缓存顺序](../patches/lua/OfflineBootstrap.lua#L714) · [原链路回放断言](../tests/lua/offline_gacha_wire_test.lua#L441)

独立复跑招募模块及原链路宿主用例，35 项通过，41 项未选择，用时 7.59 秒。`git diff --check ea1fc88 a9e0258ab5e8dca0db5e0d7da96922cdf7602342` 退出码为 0。实施者聚焦 96 项和标准套件 322 项通过，本次复审未重复标准套件。宿主仍使用按原 schema 编解码有限字段的字节适配器。APK 原生 pb、真实提示稳定帧和触控另行验收。 [实施者验证](codex-gacha-original-evidence-boundary-report.md#L77)
