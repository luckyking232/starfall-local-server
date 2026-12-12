# 底包程序迁入主仓库的已确认设计

用户已明确批准本方案并要求实施、验证 APK 一致性、按 test → main 提交。本规格记录执行边界，不另设重复批准步骤。

## 两仓库的内容

- 主仓库 `base/official-build23/`：原 `apk/` 下除 `assets/` 外的文件、`metadata/`、原 `manifest.json`。850 个原文件／210,027,675 B，包含 6 DEX、38 原生库；原始字节、原路径后缀与清单保持。
- 资源子模块 `resources/game/`：`base/official-build23/apk/assets/**`、`base/official-build23/bundles/**`、`frozen/**`。20,815 个声明输入／4,141,645,155 B。原包资源和全部冻结 AB 保留原字节。
- 子模块路径和远端 URL 保持，主仓库固定资源提交。迁移追加历史，旧 pin／标签可复现；不重写或裁剪旧历史。
- 游戏 Lua、配置种子、原 APK 身份和最终游戏行为保持；不启动原官方 App 或操作用户游戏存档。

## 清单与读取合同

原 `apk-directory-v1` 清单保持 8,777,034 B／SHA-256 `34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93`。它声明所有 14,135 个逻辑底包输入，包含迁入主仓库的 849 个载荷／元数据文件和留在资源侧的 13,286 个文件。

资源 `inventory.json` 升为 schema 3，其 `files` 只列资源侧 20,815 项。`officialApk` 保留原 size／sha256／逻辑 manifest 路径，并增加 `manifestSize`、`manifestSha256`。主仓库 `project_inputs.py` 同时固定资源 inventory 和主 manifest 的身份；不另增重复的主侧逐文件清单。

schema 3 按逻辑路径确定唯一归属：以 `apk/assets/` 或 `bundles/` 开头的底包文件只从资产根读取；其余只从主 manifest 所在目录读取。禁止按文件是否存在回退。原 schema 1 分段和 schema 2 全目录的明确调用继续支持。

独立 codec 的 `verify_directory`／`restore_apk` 接可选 `asset_root`（资源侧 `base/official-build23`）与 `expected_manifest_identity`。`read_manifest`／`input_inventory` 也支持清单身份锁。未指定资产根则维持单目录行为。CLI restore 提供 `--asset-root`。

准备器 `--base-root` 指主侧 `base/official-build23`，默认来自当前检出；可用 `STARFALL_BASE_ROOT` 指定原始入口路径。`STARFALL_RESOURCE_ROOT` 和此入口在审查重定向前不预先 resolve。两个清单身份、原目录集合、各输入哈希和原始 PlayerAssets 映射均在有效缓存命中前验证。

两根须是互不重叠的普通目录。程序树精确为 manifest＋主侧文件，资产底包树精确为剩余文件，frozen 单独精确验。链接／junction、别名、越界路径、错误归属、漏项、混版和多余物理文件拒绝。缓存、参考输出、packed 输出及运行脚本输出不能覆盖任一固定输入，发布前复核输出路径。

## Git 与验证

主仓库 `/base/**` 使用 `binary -filter` 保持原字节；已有 7 个文本式原文件含 CRLF，不能套全仓 LF 规则。逐文件比较工作树和 Git blob，所有单文件小于普通 Git 限制。私钥、生成 APK 和视频仍留本地。

先保存源码与资源旧提交、原清单和已验 APK 身份。复制并校验主侧全部 850 文件后，才从资源当前树移除对应文件；只操作逐项核实的路径，不递归清理项目目录。资源冻结子树、资产原目录和原清单身份须一致。

验收包括合成 ZIP 原字节 oracle、两源错误／输出保护／缓存测试、全量准备和 43 参考生成、原底包逐字节比较、默认 packed 重建并比对迁移前未签名 APK（大小4,194,644,518 B／SHA-256 `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a`）、完整回归及隔离检出复现。源签名包0e499a…作为既有设备候选保留；只有实际重新签名并比对后才报告新签名包一致，不用宿主结果冒充新设备测试。

资源仓库与主仓库均经临时分支 PR → test → main；资源 test 如尚无则从原 main 创建，保留正常历史。资源固定提交先可公开获取，主仓库再更新 gitlink／锁／文档并晋级。源码检查和 Pages 发布沿现有保护，不绕过检查。
