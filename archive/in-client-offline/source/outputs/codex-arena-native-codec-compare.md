# 原 APK 与宿主竞技战报协议对照

两场的原求解结果在完整 `BattleCompleteData` 上逐字段一致。每场原 APK 编出 9,747 字节，宿主测试辅助编码器编出 9,721 字节。其中 24 字节来自显式编码的空 `packed` 数组，另 2 字节来自空 `initData.neutral` 子消息。宿主求解器的完整返回表本来也包含 `neutral`，其 presence 在宿主辅助编码时丢失。

## 样本与方法

以 `e608c337b335c7a2bfabae6f3fe11d72d90062ce` 的同一 `offline_arena_native_runner.lua`、两队阵容及 4,096 个种子复跑宿主，复用此前验证的 Lua 5.4 原模块回转件。原 APK 证据来自 Lua 6.6 的 Native protobuf 输出。宿主使用原先生成 9,721 字节的 `music_host_pb.lua`；另保存编码前完整 Lua 返回值，整数使用十进制 `%d` 原样记录。

从原回转 `Proto.lua` 读取 `Proto.Schema`，由原 `Protoc.lua` 生成描述符，使用 Google protobuf 6.33.2 的动态 `BattleCompleteData` 解码两侧的全部字段。`Proto.Schema` 的 SHA-256 为 `41c8fbf3894ee81affcfa81f223bb0c79fb508f41128d7ca33bbe74f14f56dc4`，与 `build/protocol-current.proto` 统一 BOM、换行和首尾空白后文本一致。宿主完整返回表按原 schema 转为动态消息，转换时无 schema 外字段被丢弃。双方原始 bytes 中的字段编号均能在原描述符中解析。

| 对局 | 胜负 | 总帧 | 左 / 右伤害 | `seqId` | Native / 宿主字节 |
| --- | --- | ---: | ---: | ---: | ---: |
| 40 / 1 | 胜 | 1271 | 5055 / 2377 | `9007199254741001` | 9747 / 9721 |
| 1 / 40 | 负 | 1270 | 2365 / 5055 | `9007199254741002` | 9747 / 9721 |

两场左右首单位 UID 均精确保留为 `90071992547410011` 和 `90071992547410021`。解码和比较使用有符号 64 位字段及 Python 整数。胜负取同次求解的原返回与端侧摘要，`BattleCompleteData` 本身承载时间轴和统计字段。

## 26 字节的来源

| Native 独有的原始标签 | 次数 / 场 | 原始十六进制 | 增量 |
| --- | ---: | --- | ---: |
| 八个单位的 `badgeSuitIds` 空 `packed int32` | 8 | `6a00` | 16 B |
| 两队各自的 `attrItemIds` 空 `packed int32` | 2 | `3200` | 4 B |
| 两队各自的 `allSealIds` 空 `packed int32` | 2 | `5200` | 4 B |
| `initData.neutral` 空 `BattleActorData` | 1 | `3a00` | 2 B |
| **合计** | **13** | | **26 B** |

双方共同编码的叶字段字节逐路径完全相同。每场有 72 个消息节点的字段排列不同，例如 Native 顶层先写 `totalFrame`，宿主先写 `initData`。移除表中 13 个 Native 独有字段、重算长度并按字段号稳定排序后，两侧字节完全一致，重复元素的顺序仍保留。

空 `packed` 字段和省略该字段均解码为空数组。`neutral` 是具有 presence 的子消息，直接比较两个已编码战报时，Native 的 `HasField("neutral")` 为真，宿主辅助编码为假。Google protobuf 确定性重编码后，Native 为 9,723 字节，宿主仍为 9,721 字节。原始宿主求解结果中的 `neutral` 是 `{uin = 0, unitList = {}}`；以原 schema 读取这份编码前数据后，两场均与 Native 解码消息严格相等，包括 `neutral` 的存在性。两端原始包各自保留自己的编码及 SHA-256。

| 对局 | Native SHA-256 | 宿主 SHA-256 |
| --- | --- | --- |
| 1 | `ec4e9077c9908fef0c9edd237db7364a40568a6ef3be2e7fd0f53741a64fbdd7` | `0cc39e21b9d9d780b3a666fd2d80466086f7c13cdb7e031c963fbd55f7e13f79` |
| 2 | `ff59d1d07f938ce2940552bc4f1d535c10e854986d63056fd638f4c31a86c79f` | `625f17736335ca61ea21f3ec1064eb151d276d6a0e5c00ae82f8151e1f600ad2` |

## 原 APK 调度基线

沿用同次原 APK 摘要以供后续预热及调度对照。每场加载 66 个模块、运行 43 批，首场 / 次场初始化分别为 231.201 / 94.971 ms，其中模块读取与解码 112.793 / 55.420 ms，最长一次原更新 20.996 / 24.170 ms。两场共用 3.907227 s，求解期间最大 UI 帧间隔 262.451 ms，同次空闲样本最大 45.166 ms。数值来自这次设备采样。[原 APK 摘要](offline-arena-native-summary-e608.json)

## 复现文件

```powershell
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' build/codex-arena-native-codec-compare/produce_host.lua build/pytest-arena-solver-review-fix-focused/original-arena0/host build/codex-arena-native-codec-compare
python -B build/codex-arena-native-codec-compare/compare.py
```

宿主完整输出、双方解码、原始字段清单、字段排列差异及精确整数见同一对照目录。[结构化对照](../build/codex-arena-native-codec-compare/comparison.json)
