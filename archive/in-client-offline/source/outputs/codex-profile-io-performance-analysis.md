# 原 UI 大印章成长的存档开销

设备基线为 `6986cf6`。一次有效、首次处理、暖缓存的 `SealBigLevelupReq` 同步完成事务，再异步下发回包。整个请求经过 **1 次整档 `ReadAllText` 和 JSON 解码、6 次整档普通深复制、1 次存储键还原、1 次编码前整档复制、1 次 JSON 编码、1 次临时整档写入及 2 次文件复制**。其中 4 次普通深复制发生在处理器内，库存缓存刷新与回包投递各增加 1 次。文件复制另有各自的整档读写语义，计数中的 `ReadAllText` 不包含它们，也不代表设备实际物理读盘次数。

设备实测约 9 秒提交约 9 级，收敛后 UI、缓存和存档一致。Windows 单次测量中，存档路径累计 594 ms，最大一项是校验旧主档时的解码。现有设备证据没有分段耗时，存档、库存广播、长按回调和原动画各自占用尚待测量。

## 单请求路径

以下链接使用当前工作树行号。设备基线与工作树中的 Profile、Seals、Progress 相同，Bootstrap 的行号差来自额外的战斗分支。

| 环节 | 暖缓存成功请求的操作 |
| --- | --- |
| 原 UI 到 Bootstrap | 原长按首触发 0.5 s、动作间隔 0.125 s，受 `waitMsg` 与实际动作调度影响。原 `SealService` 发请求后，`localSend` 进入 `queueResponse` 并同步运行处理器。Seal 分支跳过独立体力同步。 [SealWindow 长按](/<WORKSPACE>/starfall-offline/outputs/game-source-134405/SealWindow.lua:750) · [localSend](/<WORKSPACE>/starfall-offline/patches/lua/OfflineBootstrap.lua:798) · [buildResponse](/<WORKSPACE>/starfall-offline/patches/lua/OfflineBootstrap.lua:679) |
| 预检与事务 | `OfflineSeals` 先 `load()` 查回执并核验成本，复制 1 次。`settle_once` 从同一个缓存拷出事务工作档，复制 1 次，然后扣材料、修改职业行并记录回执。回执结果另外复制 2 次，仅涉及响应对象。 [Seal 事务](/<WORKSPACE>/starfall-offline/patches/lua/OfflineSeals.lua:324) · [缓存与 load](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:175) · [settle_once](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:247) |
| `save` 与磁盘 | 复制传入档、转换存储键生成编码副本、编码并写临时档。主档存在时重读、解码及还原存储键以校验旧主档，校验成功后复制主档到备份，再复制临时档到主档并删除临时档。写入成功后复制新信封作为缓存。计 2 次普通深复制，另计存储键转换与还原各 1 次。 [save 与 revision](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:202) · [存储编解码](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:84) · [写盘与备份校验](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:152) |
| 库存同步 | `progress.record` 没有 seal 成长的 builder，直接返回。库存同步先比较 `revision()`，暖缓存下直接返回已有 revision 值。新提交触发 1 次整档 `load()` 复制，取出物品交给原客户端缓存并广播。 [任务进度路由](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProgress.lua:146) · [库存同步](/<WORKSPACE>/starfall-offline/patches/lua/OfflineBootstrap.lua:174) |
| 延迟回包 | 延迟回调在 protobuf 编码和派发前再次 `load()`，复制 1 次，再从最新档取出完整职业行。事务回执仍保留首次结果，供幂等处理。 [回包调度](/<WORKSPACE>/starfall-offline/patches/lua/OfflineBootstrap.lua:749) · [职业行投递](/<WORKSPACE>/starfall-offline/patches/lua/OfflineSeals.lua:379) |

冷缓存第一次 `load()` 会先读取、解码并还原主档，再复制返回值。`revision()` 若先遇到冷缓存，同样读取、解码并还原整档，直接返回 revision。主档损坏时还尝试备份。重复请求在 Seal 预检发现已存回执后跳过事务与写盘，正常回包仍读取最新职业行。

## Windows Lua 5.4.8 单样本

Windows NT 10.0.26300、Intel Core i5-10400、Lua 5.4.8 Win64、Windows 本机文件 I/O 适配。原 `Json`、`TableData` 和印章配置配合实际 `OfflineProfile`、`OfflineSeals`、`OfflineProgress` 运行。从 `seals-ui-starting-profile.json` 读取 **749,967 B（约 732 KiB）**，在独立研究副本内用现有材料完成一笔单级成长，验证 revision 恰增 1、回包等级一致、备份字节等于输入、输入未变化及临时档已移除。采用 `os.clock()` 单次计时，表中 0 ms 表示低于本次读数分辨率。冷指 Lua 存档缓存为空，Windows 文件缓存未清空。

| 实测环节 | 时间（ms） | 整档读／解码／普通深复制 |
| --- | ---: | --- |
| 冷 `load()` | 254 | 1／1／1。读 2、解码 195、还原 27、返回副本 29 |
| 暖 `load()` | 28 | 0／0／1 |
| 暖 `revision()` | 0 | 0／0／0 |
| 冷 `revision()` | 235 | 1／1／0。读 6、解码 201、还原 28 |
| 成长处理器 | 529 | 1／1／4。包括 `settle_once` 499、`save` 463 |
| 任务进度记录 | 0 | 0／0／0 |
| 库存上游 `revision()+load()` | 34 | 0／0／1 |
| 投递职业行读取 | 31 | 0／0／1 |
| 成长相关实测环节合计 | 594 | 1／1／6 |

成长处理器内，预检副本 29 ms、事务工作档副本 36 ms、`save` 输入副本 27 ms、更新缓存副本 26 ms。编码前转换 57 ms，原 JSON 编码 110 ms。旧主档读取 3 ms、解码 185 ms、存储键还原 31 ms。临时档写入 750,159 B 用时 0 ms，复制主档到备份 749,967 B 用时 5 ms，复制临时档到主档 750,159 B 用时 17 ms。上述分项包含在处理器时间内。

测量不含 Unity、XLua、C# 文件桥接、原库存缓存写入与广播、protobuf、定时器等待和 FairyGUI 更新。Windows 的文件 `Copy` 由二进制读写模拟，时间仅用于描述该次本机实验。 [一次性测量脚本](/<WORKSPACE>/starfall-offline/build/codex-profile-io-performance/measure.lua)

## 设备最小采样与可选边界

如需证实设备瓶颈，可在固定构建的隔离档做一次单击和一次原长按。使用 Unity 的实时钟，在只读采样器中环绕长按 `onAction`、处理器与 `save`、旧主档校验、库存广播、回包派发和原动画完成回调，只记录经过的时间及调用次数。结束后一次性读取计数，避免逐回调写日志。这样能分别得到手势间隔、同步处理占用与 UI 等待时间，采样期间沿用正常成长结算。现有 trace 只有阶段标签，能查顺序和次数，缺少分段时钟。

若设备采样证实复制占用，先考虑库存、投递各自的窄读取接口。接口仅复制所需字段并返回独立对象，保持库存广播和投递时最新完整职业行的语义。若旧主档校验占主导，可评估每槽保留此前已验证的主档文本，仍每次读取磁盘并逐字节比较。命中同一已验证内容时跳过重复解码，磁盘内容发生变化时走现有完整校验。更改应保留以下行为。

- 仅经验证的旧主档可刷新备份。主档无效时保留最后有效备份，失败后失效缓存并按重启规则恢复。保持临时档清理及原有写入、失败复位顺序。
- 槽位和缓存各自独立。冷启动看到外部替换的主档，暖缓存期间仍依据实际磁盘内容保护备份，显式导入完成后刷新所选槽缓存。当前暖 `load()` 与 `revision()` 不主动重载外部改档。
- 保持同一 session 与 sequence 的幂等性、首次回执内容、事务失败回滚、禁止嵌套，以及回包投递时读取最新职业行。存储格式继续保留稀疏数字键与 64 位整数。 [槽位路径](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:128) · [导入](/<WORKSPACE>/starfall-offline/patches/lua/OfflineProfile.lua:231)
