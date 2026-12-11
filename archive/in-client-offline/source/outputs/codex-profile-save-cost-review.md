# 原 UI 同步存档开销独立复审

## Critical

无。

## Important

- `patches/lua/OfflineProfile.lua:185`、`patches/lua/OfflineProfile.lua:169`。成功写入的有限数值可能产生恢复器拒绝的文本，随后被暖实例轮转进备份。原 `Json.encode` 用 `tostring` 格式化数字（`outputs/game-source-134405/Json.lua:18`）。在 Windows Lua 5.4.8 将 `LC_NUMERIC` 设为 `French_France.1252`，用实际编码器及内存文件夹具保存有限值 `1.5` 时，主档写出了 `"ratio":1,5`。实际 `OfflineJson.decode` 拒绝该主档，冷实例从完整备份恢复。此时同一暖实例再保存有效档，会逐字匹配坏主档并覆盖最后一份有效备份。最小复现输出 `corrupt backup after valid save true`，断言 `bad primary replaced the last valid backup` 失败，退出码为 1。若其后的主档复制同时中断，原本可用于恢复的备份已经丢失。修复应让可信文本的来源具备可恢复性保证，并回归有限小数输出在不同数值区域设定下的备份保护。该反例在宿主复现，Android 数值区域设定未经核验。

## Minor

无。

## 规格复审

不符。

审查基线 `5e404fe22429a3892a5605ab4799ad1fe677011d` 至候选 `f4f72b524d2c92a8f97c37b7579f9e9496bbf39a`。已有可信文本时，每次保存仍 `ReadAllText` 并要求精确匹配；同长度替换、未知主档、坏档、冷启动和从备份恢复后重新出现的主档均走实际解码。可信文本和快照分别留在各 store 闭包，显式备份读取不会给主档建立信任。失败分支清除可信文本，实际写盘失败重置暖快照，同步错误传播和非法输入的既有暖 `load()` 语义保持。NaN、正负无穷和原始控制字节已经纳入回归。写入成功后建立信任的条件仍漏掉上面的有限小数反例，违反只能信任可恢复编码和保留最后有效备份的要求。

提交只修改 Profile 源码和 Lua 回归。文件写入和复制顺序、存档 schema 及游戏规则保持原样。`35174f1` 的坏主档加好备份后第二次写入中断回归保持，仍检查备份文本、原始复制错误、冷暖恢复 revision、旧回执与重试。原先验证和复制之间的外部并发替换窗口沿用既有语义。

## 代码质量复审

Changes Requested.

去除保存后重复信封复制的所有权成立。新信封接收深复制输入，编码器接收单独转换出的树，`load()`、事务草稿与返回回执均有独立的副本。64 位值、稀疏数字键、跨槽回执、旧回执幂等、嵌套拒绝、同槽多实例、导入失败和部分主档复制后恢复均可追溯到对应的测试。有限小数破坏备份属于此次新增的缓存命中路径，须在通过复审前解决。

独立核对差异范围及 `git diff --check 5e404fe f4f72b5`，并执行上述一条最小反例。实现报告记录聚焦 65 项与标准 288 项通过，本次未重复运行。报告中的 595 → 351 ms 来自 Windows Lua 暖档成对测量。Android 数据由主代理在设备独立验收。

## 最小复现

在仓库根目录用 PowerShell 运行。文件夹具驻留内存。候选提交在最后一条断言失败。

```powershell
$profileReviewProbe = @'
package.path = "./patches/lua/?.lua;" .. package.path
Json = dofile("./outputs/game-source-134405/Json.lua")
local decode = require("OfflineJson").decode
local files, file = {}, {}
function file.Exists(path) return files[path] ~= nil end
function file.ReadAllText(path) return assert(files[path]) end
function file.WriteAllText(path, text) files[path] = text end
function file.Copy(source, target) files[target] = assert(files[source]) end
function file.Delete(path) files[path] = nil end
CS = {System = {IO = {Directory = {CreateDirectory = function() end}, File = file}}}
Application = {persistentDataPath = "/mem"}

local newStore = require("OfflineProfile").new_store
local store = newStore("review")
local primary = "/mem/StarfallOffline/review/profile.json"
local backup = primary .. ".bak"
local good = {actor = {uin = 10001, ratio = 1}}
assert(store.save(good) == 1)
local lastGood = files[primary]
local priorLocale = os.setlocale(nil, "numeric")
assert(os.setlocale("French_France.1252", "numeric"))
assert(tostring(1.5):find(",", 1, true), "comma decimal locale unavailable")
assert(store.save({actor = {uin = 10001, ratio = 1.5}}) == 2)
local unreadable = files[primary]
assert(os.setlocale(priorLocale, "numeric"))
assert(unreadable:find('"ratio":1,5', 1, true))
assert(not pcall(decode, unreadable), "fixture must be rejected by actual decoder")
assert(files[backup] == lastGood, "backup must be readable before retry")
assert(newStore("review").load().actor.ratio == 1, "cold load must recover backup")
assert(store.save(good) == 3)
print("corrupt backup after valid save", files[backup] == unreadable)
assert(files[backup] == lastGood, "bad primary replaced the last valid backup")
'@
$profileReviewProbe | & 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' -
```

## 二审结论

候选提交 `8e686366bed8ab08d5396f75d579e5b78b7474ee`。最终规格符合，代码质量 **Approved**。

| 分级 | 剩余问题 |
| --- | --- |
| Critical | 无 |
| Important | 无。首轮备份覆盖问题已修复 |
| Minor | 无 |

`patches/lua/OfflineProfile.lua:94` 使用原编码器同一个 `tostring` 探测数值格式。仅在它输出 JSON 小数点、输出数值有限且文本没有原始控制字节时，成功写入的文本才会成为可信主档（第 186 行）。主档读取通过完整校验仍可建立信任（第 193 行）。每次暖存档仍实际读取存在的主档，文本完全相等才跳过旧档解码（第 171 行）。修复只收紧写入文本的信任条件，保留原编码器的字节输出、成功应答、备份复制顺序和失败复位规则。

Windows Lua 5.4.8 独立复跑原反例并在 `ReadAllText` 和真实 `OfflineJson.decode` 处计数，退出码为 0。小数逗号坏主档的下一次保存读取 1 次、解码 1 次，最后一份有效备份的字节不变。默认小数点的可恢复主档下一次暖存档读取 1 次、解码 0 次，备份是之前有效主档的原字节。新增回归在 `tests/lua/offline_profile_test.lua:194`，通过保护调用恢复数值区域设置。

`git diff --check 5e404fe 8e68636` 通过，修复增量只包含 Profile 与对应 Lua 回归。实现报告记录最终候选聚焦 65 项与标准 288 项通过，本次仅复跑原反例及同一夹具的暖写计数。最终候选 594.5 → 330 ms 是 Windows Lua 成对测量，Android 候选性能待设备验证。
