# 《星落》最终安装、导入与冷启动验收契约

审计基点为 `b34ef5f`，设备已审生产为 `28457fdeffdb2f126e7319474a2a9862981a7b51`。下列路径相对于 `<WORKSPACE>/starfall-offline`，源码行号取审计基点。伴侣 Java 短路径以 `companion/app/src/main/java/dev/fallstar/offline/bridge/` 为起点。交付可用电脑辅助正常安装及导入，冷启动和运行验收才要求脱离电脑。本轮只核对本地代码、清单和历史设备证据，安装、设备操作和网络验收均留给后续专项。

## 实机已经证明的范围

| 项目 | 已有证据与结论 |
| --- | --- |
| 官方完整客户端 | `resources/clients/mumu-official-2.0.0-build23.apk` 的现场文件大小是 1,703,386,193 B，记录为 2.0.0/build23、MD5 `7ad4e2527ab17cbdcaeaac0a54b65b49`。已有 APK 原签名安装与原 UI 证据，清洁原版曾显示更新、语音、原登录界面，阻止游戏出站时停在更新失败。签名证书指纹还应由最终验收重新实取。证据见 `STATE.md:20–33`、`outputs/device-pristine-online.png`、`outputs/device-pristine-after-voice.png`、`outputs/device-pristine-network-blocked.png`。 |
| 已布置设备的无主机冷启 | 三次新游戏 PID 在伴侣上收到本机版本请求并进入真实档原主城。记录普通 shell UID 2000、无电脑镜像、无新增 CA、hosts 原样、全局 HTTP proxy 为 null。12 月 8 日仍有本机 SNI 命中、明确的 `GET /Android/UpdateInfo/updateinfo.json` 和非目标 SNI 被拒的日志。这一轮的日志也明确出现系统上游 DNS `10.1.1.1`。证据见 `STATE.md:58–69`、`outputs/device-codex-cold-launch-logcat.txt:13–17,170–171`、`outputs/device-codex-actor-cold-bridge.txt:341–342`、`outputs/companion-cold-verified-2.png`、`outputs/companion-cold-verified-3.png`。 |
| 归档、槽位及同档冷恢复 | 已导入一份真实账号原始 protobuf，以原主城、卡牌属性、第三章 07 节点、徽章、商店验收。扩展种子部署记录为 30 个 `.pb`，实测 41 卡、56 种物品、184 初始归档体力、23 徽章、42 卡牌时装、17 引导、101 卡池、3 家商店、4 章节，原编队确实为空。已保存独立槽位和正式槽，原账号冷启报告核对 9 笔旧回执并保持业务档。证据见 `STATE.md:35–42,64–69,258,311,398–406`、`outputs/device-archive-real-home.png`、`outputs/device-extended-chapter-map.png`、`outputs/offline-actor-cold-report.txt:1`。 |
| 开发机普通 shell 写入能力 | 已布置 MuMu 上的独立竞技研究子目录有普通 UID 2000 的写入证据。`build/codex-resume-20261208/stage-arena-native-solver.py:20–32` 先验 `id` 和当前研究槽，再 `mkdir`、`adb push`、设备端逐 SHA256。正式档一度普通 shell 读不出，强停后才短暂 root 备份并恢复 UID 2000。目录权限与初装状态决定可用性，这些证据只覆盖各自的实际路径。证据见 `STATE.md:311,406`、`outputs/codex-arena-solver-native-acceptance.md:3,44`。 |

`build/releases/28457fdeffdb/manifest.json` 本轮复核为 41 文件、542,012 B。`STATE.md:5–13` 记录的当前生产和各保留档仍以该节为准。已布置设备冷启、组件普通 shell 写入、全新设备非 root 安装导入是三项独立验收。历史 root 用于停止游戏后的备份与部署，最终记录要覆盖从首次装包到第一次进原 UI 的整个 UID 时间线。

## 伴侣、固定 SNI 与出网

- `companion/app/src/main/AndroidManifest.xml:7–24,34–46` 声明游戏包可见性、前台 VPN 服务、网络权限。`BridgeVpnService.java:47–59,105–148` 建 IPv4 TUN 默认路由，按安装情况加 `cn.haoplay.game.and.elpis` 和旧试验包 `.offline`，自检模式只加伴侣。现有 12 月 8 日记录的两包都曾被加入允许表。交付环境应实取允许表和包清单。
- `BridgeVpnService.java:150–173` 与 `core/TcpEngine.java:109–135,195–246` 限定目标 TCP 443、逐流解析 ClientHello、仅匹配 `elpis.17995cdn.com` SNI（大小写不敏感），随后转到 `127.0.0.1:18443`。其他端口、域名、非 TLS 或无有效 SNI 走拒绝分支。`core/BridgeTlsServer.java:37–82,121–149` 在回环 TLS 终止，`core/HttpResponder.java:68–91` 只为 GET/HEAD、路径后缀 `/updateinfo.json` 返回内置原始内容，其余 404。游戏实际发的是 `/Android/UpdateInfo/updateinfo.json`。现有版本服务没有 AB、目录、Lua 或存档导入接口。
- `BridgeVpnService.java:295–305` 从伴侣 assets 装入 PKCS#12 和版本文件，`tools/make-bridge-cert.sh:14–30` 固定本地 TLS 证书 CN/SAN 为该 CDN 域，另有独立伴侣签名证书。`tools/build-companion.sh:25–37,65–74` 原字节复制版本文件、以独立密钥签伴侣并验签。本轮核对两个 `updateinfo.json` 均为 534 B、SHA256 `455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836`。原 APK 接受该响应有冷启实证。`companion/tests/java/dev/fallstar/offline/bridge/tests/BridgeTlsServerTest.java:35,70–87` 使用测试客户端自己的 trust-all，证明回环服务器能工作，原包信任行为由前述设备日志与原 UI 验收。
- `BridgeVpnService.java:109–125,182–197,263–292` 把 UDP 53 通过 `protect()` 发给系统 IPv4 DNS，缺上游时回退 MuMu 的 `10.0.2.3`。`core/UdpDnsProxy.java:82–153` 实际选择上游并发送，尚无本地目标域应答。原 `CheckUpdate` 从 `Checking` 进入 `GetUpdateInfoAsync`，原生 `GetUpdateInfoRequest` 用 UnityWebRequest 发请求，早于 `files/o` 置 `Assets.Updatable=false`。进入 `o` 后，本地登录和业务 `Net.Send` 已在 `OfflineBootstrap.lua:1063–1072` 换成本地派发，DNS 不是这些本地业务处理器的前置条件。对每次冷启动，域名须先有可用解析结果，历史 CDN IP 是否可达与桥接无关，已有 DNS 缓存也可能供出地址。另有 `internetReachability` 检查出现在原 AB 下载分支，不能据此判定版本首检会在飞行模式下提前失败。证据见 `outputs/research/dis-flow.txt:1300,1446,1892,2161–2188`、`outputs/research/dis-all.txt:1845,1904–1926,3839–3851` 和 `patches/offline.lua:83–98`。
- 已有目标网隔离证据有两个口径。早期以游戏 UID 出站阻断与临时 hosts 绑定指向电脑本地镜像，保留 `GET` 和 200 及战斗、存档恢复，只覆盖该次已布置镜像的游戏出站。后来去掉 hosts、电脑镜像和额外 CA，以伴侣 TUN 拒绝非目标 TLS、将目标 TCP 转回环；12 月 4 日历史日志在版本 GET 前有实际 UDP DNS 流发往 `10.1.1.1`，未记录查询域名，无法逐条归到 CDN。两轮足以说明游戏版本 GET 可在目标 CDN 不承接连接时本地完成，飞行或无任何外网解析支持的冷启仍待实测。证据见 `STATE.md:43–65`、`outputs/offline-mirror-requests.jsonl:10,29–32`、`outputs/companion-logcat-before-manual-third.log:2121–2123,2171`。若无缓存实测卡在解析，再复用现有 DNS 入口提供固定 CDN 名本地应答、限制其他查询并重复测试，保留场景中的系统网络状态与真实失败阶段。
- `MainActivity.java:45–85,149–207` 已实现启动桥、停止、设备自检及启动游戏，用户经 `VpnService.prepare()` 授权。`LaunchPlan.java:3–5` 固定原包及 `com.pn.sdk.activitys.PnAppStartUpActivity` 回退。当前游戏启动在 `startForegroundService()` 后固定等 1 秒，缺少 TUN 与 TLS 就绪回执；运行中服务直接返回 `START_STICKY`，自检切游戏模式也应实点核对。`BridgeVpnService.java:81–107,378–416` 有手动停和 `onDestroy()` 收尾，关闭 scheduler、连接、DNS、TLS、TUN 与通知。代码还存在 TLS 已启动、TUN 尚未建立时，异常调用 `stopBridge()` 会命中早退的路径，撤销与启动失败后的清理须验收。

### 无缓存 DNS 的最小改动和校验

现实现对进入 TUN 的有效 UDP 53 流会在 `UdpDnsProxy.onPacket` 里获取或新建 `protect()` 的上游 socket，直接转发，不检查被查域名 (`core/UdpDnsProxy.java:81–145`)。因此**发生 CDN 缓存未命中且游戏走这条 DNS 路径时**，现实现只能等上游给地址。日志没有证明每次游戏冷启都重新向外询问固定 CDN。主机可断开与上游解析可用并不冲突。

- 最少改动集中在 `BridgeVpnService.java:116–125,182–220` 和现有 `UdpDnsProxy`。游戏模式向 TUN 注册一处桥本地的虚拟 IPv4 DNS，UDP 53 在代理内应答固定的 `elpis.17995cdn.com`，复用 `UdpDatagram`、`IPv4Packet` 和原回包 transport。A 返回桥选定的虚拟 IPv4 地址，AAAA 明确正常无数据，避免引出当前未转发的 IPv6 TCP 连接。非目标域给明确拒绝或无记录，游戏模式不启用 `protect()` 上游 DNS；如果自检保留上游分支，将其和交付游戏模式分开测试。DNS 只帮助原游戏形成 socket，`TcpEngine` 的既有 TCP 443/固定 SNI 核验与回环 TLS 保持，连接虚拟地址仍须经过 SNI 门。
- 最小用例为有记录的目标 A、目标 AAAA 无数据、A/AAAA 并发和重复查询、非目标及相似域、无效或截断问题、已有常见 EDNS 查询也能完成。在 TUN 回包核对 DNS ID、原问题、类型/类、响应位、原查询目的地址/端口作为回包源、原客户端地址/端口作为回包目标，并断言游戏模式未创建上游 socket。当前上游路径 `socket.connect(server)` 把收包限定于选中的 DNS 对端，`onReply` 之后只是交换地址再保留原载荷，未做 DNS 事务或问题匹配。若保留联网自检路径，验证错误来源或未匹配 ID/问题的响应不被接受。证据见 `core/UdpDnsProxy.java:125–145,149–204`、`companion/tests/java/dev/fallstar/offline/bridge/tests/UdpDnsProxyTest.java:38–61,127–183`。
- 端到端再查本地 DNS 地址确实能引出原版目标 SNI，非目标、无 SNI、普通 UDP、TCP 853 等保持现有边界。记录设备系统解析策略以及在飞行模式/有链路无出口时的表现，确认无公网查询、无 CDN 连接、TLS 请求进回环且返回版本正文，之后进原 Home。若缺底层链路时 Android 不创建可用网络或 Unity 未发包，按实际卡点复核；DNS 单元测试不能证明这种模式已走通。

## 全新非 root 设备的安装与写入

### 可以沿用的工具和布局

1. `tools/android_resources.py:150–224,226–298` 从完整官方 APK 提取 `PlayerAssets`，从冻结 CDN 快照 `134405862109014364` 构造料表。总快照 13,058 个 AB、3,670,234,339 B，合并后的 `build/device-staging-cdn/staging-manifest.json` 实查为 7,539 文件、4,079,831,747 B。包括 11 个原 PlayerAssets、7,523 个非 packed AB、5 个版本和目录文件。`Bundles/versions.json` 用 CDN 原字节 367 B、MD5 `7f339db6e8889d6f27d2eaaebeb78596`，保留原 Data 目录文件。误用格式化版本曾触发原更新器清缓存。见 `STATE.md:22–25`。
2. `tools/android_resources.py:396–429,444–454,537–570,571–690,707–749` 的 `stage`/`verify`/`push` 已构造、验证、传输资源，可按大小及 MD5 续传，对已证实的 packed 冲突可显式隔离，保留未知文件。目标是 `/sdcard/Android/data/cn.haoplay.game.and.elpis/files`。`push()` 返回属于传输阶段，需再以 `verify --device --full --staging … --adb … --serial …` 读取远端实际内容。主机测试的 `tests/test_android_resources.py:648–719,751–788` 用模拟设备证明覆盖、重试和冲突策略，真机路径权限须独立验。
3. `tools/original_lua_bundle.py:17–24,103–151` 以 193 字节明文 stub 执行 `dofile(Application.persistentDataPath.."/o")`，保持 bundle 尺寸并回读其他 Lua 内容不变。正式产物 `outputs/offline-original-format/a3823a6ad7a5012068c80df2e86ebe11.bundle` 本轮复核为 7,897,630 B，SHA256 `1a2d85bac440c0ba4e4dee021480ba24f85866c279bbd352e631773faf9c8f96`。原装底料清单对此文件仍登记官方 MD5。由此应先验证底料，再按单项覆盖清单验 stub，防止再次运行原装 `push` 把 stub 当成同尺寸坏文件换回官方本体。安装后验证按复合预期检查覆盖项，原 Data、其他 AB 与 APK 保持原样。
4. `build/codex-resume-20261208/make-reviewed-release.py:8–40` 从固定提交导出 `o`、`lua/*.lua` 与每文件 SHA256。部署映射是 `files/o` 和 `files/StarfallOffline/lua/*.lua`，`lua/` 是发布目录中的相对路径。`patches/offline.lua:1–3,73–104` 从持久化目录加载明文模块，关闭 `CS.xasset.Assets.Updatable` 与 `SDKManager.UseSDK`；这段晚于 C# `CheckUpdate`。伴侣必须先接住首检，缓存接受后才执行 stub 和 `o`。`tools/offline_packager.py:10–87`、`tools/offline_apk.py:19–60,114–131` 是修改后 APK 路线的历史工具，当前交付以独立官方原 APK 与外置文件为准。见 `docs/superpowers/plans/2026-12-04-original-seven-phase-plan.md:16–24,122–134`。

### 当前缺少的写入入口

- `files` 是游戏的 **app-specific external storage**。当前项目读写的 `StarfallOffline` 属独立游戏档，路径在 `Android/data/<游戏包>/files`，与 `/data/user/0/<游戏包>` 的内部私有沙箱有别。Android scoped storage 下，伴侣的普通应用 UID 以及读入用户文件的 SAF URI 不会授予写入另一包 `Android/data` 的能力。伴侣的 manifest 和 `MainActivity.java:32–207` 只有桥接/启动，缺少系统文件选择、已授权写入目的地以及导入。原 APK 已保存的对照元数据 `build/ab-app-entry-clean/decoded/apktool.yml:6–11` 指向 target 31、2.0.0/build23；同目录 `AndroidManifest.xml:88,95–101,122–125` 显示 `allowBackup=false`、原 Launcher、未导出的 UniWebView FileProvider。未找到可让另一应用导入这些任意相对路径的现成入口。VPN 授权与文件写入无关，标准 SAF 或单纯给伴侣读权限均不构成此写入证据。
- 首选复用主机已有 ADB 导入，在**从未 root 的干净设备**按普通 shell 测同一实际文件路径。已布置 MuMu 的证据只覆盖当时的研究目录，其他系统、新建目录和正式档既有权限需要各自验证。若该验证通过，现有 CLI 负责辅助开通，后续从首次离线冷启起脱离电脑。应从首次装包起保留实际 UID 证据。
- 手机本地的一键导入属于当前缺少的界面及能力。若以后交付该入口，还需证明官方签名客户端或目标 Android 的受支持机制能写完 `Bundles`、`o`、`StarfallOffline/lua`、原生资产和用户种子。当前优先补齐电脑辅助流程中的归档升级、断点提交与失败恢复验收。

## 原账号归档、独立槽位与新玩家

- `tools/account_archive.py:66–104,277–324,342–475,507–548` 在获准的联网采集阶段使用白名单只读请求，保留原始响应 body/消息及哈希、请求参数摘要和 ret code。`tools/archive_seed.py:37–52,55–123` 离线验采集清单和每份 body 的大小/SHA256，校验补充归档同资源版，要求成功的核心响应并筛选可选项，导出固定 `.pb` 种子目录。采集登录凭据不随最终导入包分发，离线运行读取已导出的种子。
- `patches/lua/OfflineArchive.lua:52–109,203–250` 从 `files/StarfallOffline/archive/<响应名>.pb` 用原 protobuf 读入。核心条件是有效 actor、主线场景/章节及非空卡牌；首次建立真实档，后续按 dirty 标记和缺项迁移。已核对的来源属于同一真实账号。Lua 端直接解码 `.pb`，客户端开机不会验种子清单，当前只有一个固定 archive 源目录，故用户导入必须在进入 Bootstrap 前验证资源版本、完整性和目标账号/档槽。不同真实账号的独立选源、显式换档保护和失败恢复尚无产品入口。
- `patches/lua/OfflineBootstrap.lua:73–119` 读 `files/StarfallOffline/profile-slot.txt`，无文件时按有效归档选 `archive` 或 `default`，只对正式 `archive` 启用归档回包，旁槽可从归档取第一章结构作为研究基线。`patches/lua/OfflineProfile.lua:118–267,269–308` 已实现每槽的 `profile.json`/`.bak`/`.tmp`、schema v1、丢坏主档时回退有效备份、`export_text()`、`import_text()` 与事务回执。写入是 temp + 有效主档旋转 + Copy，测试证明了若干中断点的可恢复行为。`tests/lua/offline_profile_test.lua:228–308,415–453,481–523` 校验独立 store 槽隔离、64 位与中断恢复、中断导入及重复不入账，切换/导出/选文件没有 Android 用户界面。双档皆无有效数据时当前 Bootstrap 会走默认或归档建档，因此最终恢复入口应先标识丢失/损坏，保留失败原件并要求明确选择来源，避免静默用初始化代替已存在的业务档。
- 默认档已有本地身份、初始体力和研究主线。`b34ef5f:patches/lua/OfflineBootstrap.lua:17–65,200–215,1023–1036` 固定返回 `actorExist=true`，从第一章 `50110102` 且已过一节点开始，设置 `GuideMgr.jumpNewHand=true`。`GetGuideProgressReq` 读归档或现有完成项（同文件 `396–398`）。没有 `CreateActorReq` 的正式本地入口，也缺原序章、初始卡组、首次编队/战斗/总攻、首轮养成及主城和功能渐进解锁的验收。`docs/superpowers/plans/2026-12-04-original-seven-phase-plan.md:116–125` 给出新旧玩家双入口目标。原规则未证部分仍按现行缺证集中核对处理。

## 原生竞技物理资产

`tools/arena_runtime_assets.py:16–23,28–82,85–142` 从冻结快照的两个官方包核对包名、大小和 MD5，按 `OfflineArenaModules.lua` 白名单直接提取原 `TextAsset.m_Script`，校验物理头 `1b4c756100`，导出与 TextAsset 同名的 `.lua` 文件和 `provenance.json`（逐文件字节数、SHA256、原包来源），不相容的已存在目标即拒绝。`build/pytest-arena-solver-native/134405862109014364/provenance.json` 实查为 341 个原模块、合计 19,438,731 B，其中 44 逻辑、43 配置基表、254 个 `BaseMonster` 分片。`tools/extract_lua_bundle.py:28–30` 给宿主提取件插 `54`，已有原 VM `format mismatch` 现场记录。运行期私域资产用上面的物理导出，不能用 `outputs/game-code-134405` 替代。证据见 `STATE.md:401,406`、`outputs/codex-arena-solver-report.md:45–61`。

设备研究目录 `files/arena-solver-research/native-assets/134405862109014364` 已全 SHA 核对，原 Lua 6.6 下两场完整求解与边界样本已有记录。发布仍须把同版物理资产纳入正式复合清单，跟随最终生产 `read_module` 的确切路径导入并复核，且在未预置研究目录的干净安装验收原对练与原战报回放。研究目录的手工投放、宿主测试、两模块 ABI 或单独原生求解均不能代替正式入口。证据见 `patches/lua/OfflineArenaSolver.lua:114–136,258–272`、`outputs/codex-arena-solver-native-acceptance.md:3–39,44`。

## 最终验收步骤

1. **固定候选**。记录原 APK 原件 SHA256、签名证书指纹、包名和版本，对照安装后签名及版本。记录伴侣 APK 版本、签名、固定更新文件，冻结资源和独立覆盖清单分别列文件路径、大小和哈希。清单包含 stub、`o`、Lua、原生资产，用户账号包和槽位备份独立存放。先备份既有档，再用厂态实体设备或无设备快照依赖的干净支持设备验首次安装。
2. **全程非 root 首装与导入**。先按系统正常安装官方 APK，初始化游戏专属外置路径所需条件实测后记录，跳过真实登录。在游戏未运行时先装入原资源并远端回验，再装 Lua 模块、原生资产、私有种子/档及槽选择，最后应用经校验的 `o` 与 stub，提交完之后才允许启动。若须首次启动才生成外置目录，先装伴侣并接住首检，证明初始化不会把候选资源清除。记录实际写入权限、每阶段 UID、设备回读和全新目标权限。重复导入和中断重试应保留已有正式档，完整载荷可校验后才激活槽位。电脑可参与本步骤，之后断开。
3. **断网冷启与原 UI**。开机前断开主机和镜像，干净设备记录 hosts、系统 HTTP/Wi-Fi proxy、用户和系统 CA 基线，验收时再次比对。首次伴侣手动授权及拒绝路径都实点，在飞行模式做一轮；若平台 VPN/网络可用判断阻止，再单独记录有链路但上游完全无出口的冷启结果。排除先前已解析的 DNS/应用进程和旧游戏缓存假通过，以新 PID、TLS/SNI、版本 GET 与 200、原始版本哈希、Lua `bootstrap`/`enterHome`、原 Home 与实际操作记录连成证据。至少三次冷启，其中覆盖设备重启；另用无出口网络侧测量证实游戏与伴侣均未向公网/真实游戏服务器发送请求，并记录 DNS 到本机的路径。原 UI 实点账号、关卡、养成、活动与各已交付系统。
4. **导入、复原与升级**。在已证明的入口导入真实归档至正式槽，单独创建新号槽，确认启动时角色、物资、章节、教程与原 UI 一致；轮换 A/B 比对非当前槽逐字节保持。各做一笔真操作并导出，强停后从有效主档恢复，另在专用槽模拟主档损坏和写入中断，重启核对有效 `.bak`、校验后的显式导入、拒绝坏输入、64 位 ID、原回执幂等和不重复发奖。核实合法业务变化与 `transactionSession` 自增；至少一次覆盖应用升级、一次从备份重装，避免误把原地保留文件当作导入成功。
5. **停止、撤销与卸载**。先用伴侣内“停止”，再授权重启，系统 VPN 设置中撤销授权，最后在已导出备份的验收设备卸载伴侣。分别核对 TUN、18443 listener、通知、后台任务和其他应用网络，含启动失败与重复启停。无桥且无网络时原包冷启应在首检明确失败，属于必要性对照。最终保持可玩时只保留正式伴侣和用户授权，撤掉研究加载器、观测器、旧试验包、临时调试授权及开发期间实际存在的临时 NAT/hosts/CA/proxy。已建立的原账号备份与正式槽完整性应由回执或恢复记录证明。

## 可接手的下一项

优先领取「干净设备普通 shell 安装导入验证」，在独立设备以合成槽执行，复用 `android_resources`、固定提交发布脚本、原格式 stub 和 `archive_seed`，整理同一份复合清单与顺序。最早的技术检查点是普通 UID 是否能写入并回读 `files/o`、`Bundles` 和 `StarfallOffline`，以及原 APK 首检之后是否真的读取这些路径。通过后再完成整批资源、恢复、无主机运行和清理验收。若目标设备普通 shell 无法写入，则先验证该设备上受支持的写入方式，保持官方原包路线。无缓存 DNS 和无出口冷启可以独立验证，记录其具体失败阶段。
