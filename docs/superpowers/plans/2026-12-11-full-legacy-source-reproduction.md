# 完整旧工程开源与复现 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** 在独立分支公开全部自有旧工程及支撑代码，让新开发者从干净目录获取固定输入、运行标准测试、构建伴侣和生成可安装材料，继续开发已有系统。

**Architecture:** 保留 `archive/in-client-offline/source` 的完整旧源码，在相邻 `reproduction` 提供固定版本清单和可移植准备入口。原 APK/AB 从公开发行入口获取并校验；宿主派生件、设备物理件、合成示例、密钥均在操作者本地生成。竞技候选和世界 BOSS 工作均公开，区分版本及未完成验收。

**Tech Stack:** Python 3.13、Lua 5.4.8、JDK 17、Windows Git Bash、Android Build Tools 35.0.0、固定 unluac、UnityPy、pytest、protobuf。

## Global Constraints

- 用户要求“全盘开源，别人能直接复现到和我们一样的程度，并且继续开发”，不能以摘要和不可应用补丁代替运行工程。当前根目录独立服务端不切换到旧接入方式；本任务只发布可复现的旧工程子项目。
- 所有工作只在本独立工作树内。旧主树、竞技候选、当前服务端开发分支、游戏安装和账号数据不动。不操作 ADB，不操作官方账号，不上传真实回包/档案/凭据/私钥。
- 完整公开自有逻辑、测试、支撑脚本、接口定义、来源说明和生成配方。第三方工具保留许可；原游戏二进制只由公开官方地址下载或用户合法本地缓存提供。
- 固定源码基线 `6f9bb4d700343a020c208ca7493402beece48c61`，竞技候选 `21210be1d9ea13c7b3594994295ed7cebef1dab9`，世界 BOSS 为冻结 12 文件未完成版本。它们的测试与实机状态不能合并成全绿结论。
- 固定原 APK 1,703,386,193B、MD5 `7ad4e2527ab17cbdcaeaac0a54b65b49`、SHA256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`。公开入口 `https://store-api.mumu.163.com/api/pkg/downlink/113299.apk` 自动得到临时下载链接，禁止把临时 query 写进源码/公开日志。
- 固定快照 `134405862109014364`、13,058 包、3,670,234,339B；固定版本文件367B/MD5 `7f339db6e8889d6f27d2eaaebeb78596`。534B CRLF 更新资产按冻结字段生成并核 SHA256 `455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836`，不读取当前 updateinfo 冒充旧版本。
- 固定 unluac 796256B/SHA256 `98be0fa84ac73ca66dce2842a2e4512226f4c611b6500dc96415571fc5538fcc`，opmap SHA256 `f3c700dcf890152a2d4461b5da1912d8d56692a7deb97fb4d9670aee1f58f859`。内置 MIT 许可和作者声明必须保留。
- 宿主规范化字节码插 0x54；设备341个原物理模块19,438,731B不得插入该字节。原 schema343380B/SHA256 `41c8fbf3894ee81affcfa81f223bb0c79fb508f41128d7ca33bbe74f14f56dc4`，公开接口定义与其描述符需核来源。
- 新增复现工具先用合成输入 RED，再 GREEN；所有输出越界/错 hash/已存在目标都明确失败。真实资源可用本地缓存验证，不再大量下载。

## Task 1: 完整可移植准备、测试及构建入口

**Owner:** 单一复现实现者；不改 Task 2 文件和根 README/STATE/SNAPSHOT。

**Files:** `archive/in-client-offline/reproduction/reproduce.py`、该目录的依赖锁与工具说明、`source/tests/conftest.py` 或窄范围路径解析适配、新复现测试。根提供冻结索引、opmap、unluac 及两个自有宿主辅助文件。

**Interfaces:** 子项目根为 `source`；原料默认生成到 `source/resources`、`source/outputs`、`source/build`，均忽略。`prepare --cache <frozen-snapshot> --apk <apk>`、`test-host`、`build-bridge`、`stage-device-payload --output <new-dir>` 或等价清晰子命令。`--lua`/环境 `LUA54` 和 `LUAC54` 支持显式路径，其他项目路径不作为后备依赖。Task 2 消费 `reproduction/protocol/descriptor.json` 和准备出的配置/逻辑模块。

- [x] RED：空目录准备失败须准确指缺件；错版本/错 hash 拒绝且不留下成功清单；新目标保护；合成下载数据和 fixture 覆盖 resume、LF/CRLF、参数路径。
- [x] GREEN：从固定清单重建元数据，下载/缓存校验逐包，提取原模块，派生原源/宿主模块并跟踪失败名单；补齐公开邮件和同规模 Profile 性能夹具；移除硬编码 Lua、兄弟仓和旧 dist 依赖。
- [x] 利用现有 `android_resources`、`original_lua_bundle`、`arena_runtime_assets`、证书/伴侣脚本和原料校验，不重写游戏逻辑或重走失败大包路线。设备输出包含原底料清单、stub覆盖、Lua、物理模块与清单，不自动写设备或覆盖存档。
- [x] 从私有审计 `repro-contracts.md` 落实两个自有 helper、LLVM、JDK/SDK、opmap/JAR、固定原模块和两项合成夹具。关键缺件不以 skip/快照代替。
- [x] 报告具体 RED/GREEN 命令与来源；只写任务文件，不提交共享暂存区。完整结果交根复核和统一提交。

## Task 2: 无个人账号的公开示例种子

**Owner:** 合成种子实现者；仅 `source/tools/public_demo_seed.py`、必要同名前缀 helper、`source/tests/test_public_demo_seed.py` 和自己的说明。

**Interfaces:** `python -m tools.public_demo_seed --schema <descriptor.json> --config <prepared-original-modules> --output <new-path>/StarfallOffline/archive`。使用公开原接口描述符和冻结配置；不得从真实 profile/响应拷贝。依赖的固定接口由根提供，配置由 Task 1 生成。

- [x] RED：按原真实 schema 检验七份基础响应、合成 int64 身份、卡牌/时装/技能对应、同源章节、manifest/hash、新目录保护与可重建字节；已有档、坏 descriptor/config 均拒绝。
- [x] GREEN：按 `public-seed-contracts.md` 生成 EnterGame、主线、Home场景2、章节、卡牌、物品、编队的真实 protobuf 消息体。角色从原配置选择，属性由原公式计算；不能用零面板空包冒充完成。示例起始资源明确标为开发赠予，原掉落、价格、随机规则不改变。
- [x] 稳定合成玩家昵称和身份，原 `archive` 槽启用条件保持；manifest 标记 `source=synthetic_public_demo/localSimulation=true`。不预写交易、战报、通关或抽卡回执；不覆盖任何现有目录。
- [x] 独立 schema 解码/原消费者或导入器验证，说明与原机历史档范围差异，不将未测示例算作原 UI 通过。

## Task 3: 根集成与干净目录交付

- [ ] 所有既有源码、未完成 overlay 的可开发形式、支撑代码、许可证和版本清单可见；无隐藏 sibling/cache 依赖。
- [ ] 固定各作者产物并独立复审；原副本与公开适配逐文件记录来源和 hash，Git 属性保证跨 checkout 字节一致。
- [x] 另建干净目录，只用公开代码、明确版本工具和经 hash 校验的缓存/官方输入，运行旧标准套件与伴侣构建、示例种子和设备材料生成，保留精确通过/失败/skip。
- [x] 根独立服务端现有检查继续通过；README 以克隆、准备、测试、构建、示例、已知缺口和继续开发顺序描述，不称完整游戏。
- [ ] 只向 `archive/legacy-offline-20261211` 推送，核远端 HEAD/目录/CI。不合入 main/test，不上传账号/游戏资源/私钥，不改其它开发工作树。
