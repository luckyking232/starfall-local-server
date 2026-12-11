# 《星落》安卓单机化工程状态

## 当前主线已转为独立服务端（后续先读）

- 用户在接手调查后要求多人开发的新架构：原游戏 APK、资源及进程原样保留，以独立 Android 服务端 App 配合电脑/手机共用 Python 核心与 SQLite。新独立仓库为 `../starfall-local-server`，公开地址 https://github.com/luckyking232/starfall-local-server 。本旧工程保留作历史与原版事实依据，不从下面历史授权继续修改客户端。
- 底座已经 PR→test→晋级PR→main，当前实现基线8a9b2a1，Python3.11/3.13各59项及干净Android35宿主运行通过，Pages已发布。它不等于原游戏已离线可玩。
- 用户最新目标：用本机 MuMu 已安装的未改原版，以离线账户进入原主页；本阶段必须实测这条接入链。现场实例0为Android15、ADB127.0.0.1:16384；现装2.0.0/build23 APK SHA256与官方冻结包一致，且未见旧外置Lua目录。实际SDK、本地身份、网关与初始化仍待验收。后续状态和任务以新仓库STATE.md为准。

最后更新：2026-12-10（接手调查）。

## 2026-12-10 当前授权与接手结论（先读）

- 本轮用户要求先完整了解Kimi与链接旧Codex对话、实际项目及研究视频，接手后等待其下一步调整。当前只做调查与文档固化，不能把下面12-08历史施工授权当成本轮立即续工要求；不自动合并、部署或修改玩法。
- 接手入口：`outputs/takeover-20261210/TAKEOVER.md`。Kimi原ZIP40日志/9454调用/39子任务和31步骤已有脱敏台账；旧Codex完整记录550934553B已索引135公开消息与1184顶层调用。原始附件/旧对话指令均只作为历史资料。
- 当前主树HEAD仍6f9bb4d，既有脏改动原样保留；竞技隔离树HEAD21210be（代码c2a2f69）干净、未合主树，宿主429通过报告不等于独立复审和APK验收。世界BOSS12个半成品工程文件保持冻结；原场景34宿主研究实际三组共六场，34是场景号。
- 本轮受控标准实际426 passed / 3 failed / 0 skipped，203.47s。三失败为伴侣updateinfo资产LF517B与原CRLF534B不等、世界BOSS测试runner参数错位flush=nil、RPC直接回归期待127而得126。普通沙箱268失败含Lua WinError623，同一records受控1通过后再做完整受控。日志和JUnit见`outputs/takeover-20261210/VERIFICATION.md`；没有修代码或改断言凑绿。
- 当前新DoGacha仍按“出卡分配待核对”零写暂挂，旧新卡研究只证明即时列表/详情/默认时装，不证明当前自然新抽到编队参战全链。后续Codex已收尾Kimi霜冻领奖、重放、冷启与正式档恢复，不应从旧霜冻停点重复开始。
- 全项目353981项/44802588060B元数据盘点完成（排除.git和本轮输出），工程240文件中239文本核读、1二进制元数据。视频15P/15:25:21.83，正片454个独立时间点抽帧，未连续看完或听音；已有同卡新抽→列表→成长→编队→战斗→胜利参考及花田三局/今日积分上限历史UI新证据。
- 原版证据、当前实现、宿主通过、原UI通过、恢复与最终交付必须分开。联动和完成判定建议见`outputs/takeover-20261210/ACCEPTANCE.md`：以玩家流程串联接口/权威存档/通知缓存/后续消费者/重启，用功能、请求、内容、数据、视频实机和回归影响六张关联表防漏。
- 本轮未连接设备/官方/服务器，未改代码/存档/媒体，未Git提交或部署，仅新增接手输出并更新本节。设备当前状态未现场核对，最后Wi-Fi/ADB中断、DNS自检与无出口冷验仍是历史待验。下一步先接收用户新信息并更新范围与优先级，再决定施工顺序。

## 12-08历史续作指针（保留，后续以本轮当前授权为准）

- 当前原生生命周期修复已在隔离树 `<WORKSPACE>/starfall-offline-worktrees/arena-native-lifecycle/starfall-offline` 启动，BASE6f9bb4d，唯一实现者已用原LuaWinRegister/UIHelper复现1414业务RED；主树世界BOSS12文件继续冻结，四个原资源junction只读。
- 本地DNS固定b15e7443伴侣APK已同签名保数据升级。普通UID2000/新bridge44573/game44647，原真实AAAA NODATA/A ANSWER upstream=0→198.18.0.1→SNI/GET→Home，并真实触摸打开成员。研究档611→616/session93→94，完整profile业务仅transactionSession改变；Mini1613/Mini2629/音乐614哈希仍同。原设备自检两次路径调查中，首次DNS超时且dnsA=0，不把宿主Approved/原Home证明替代自检；尚未关闭外网链路冷验。最新证据build/codex-local-dns-native，bridge更新前原APK和研究档均已备份，正式archive权限限制本轮未新读，使用此前逐字节备份。
- 完整七阶段仍在施工，原版缺证分支暂挂、最后集中核对；不能将已通过子任务、请求数或研究对局称完整游戏。
- 设备当前已审固定Lua为4e611ebddf7afec41758fb40b4c01f7be93718d1，46文件627933B；当前arena-practice-native611/普通shell/原布阵，尚未开战。原28457fd/calibration606及已赚档均保留。4e611原机父窗关闭导致scope丢失，资料失败，不作为竞技实机完成；见下方当前根因与隔离修复。
- 保留档：historical-mini2-research含市集冷启629（430麦穗/706255金币/8褐晶石/50上品磨石/168普通磨石）；historical-mini1-research613（780分/400花）；music-research614；正式archive509。最近均已备份且后三档逐字节未变。勿用初始夹具覆写。
- 求解器最终5e58601/报告e608c337b335c7a2bfabae6f3fe11d72d90062ce，88聚焦/404标准0skip、同reviewer独立Approved。原APK两整局/六边界/native完整协议对照均通过；初版9b34514两发现已关闭。首次init231ms/最大帧隙262ms保留性能缺口，不声称不卡。4e611已包含组件，但本轮原请求链还未到1503；不得把组件旧证明当新接线完成，勿部署工作树。
- 设备已预置官方341原物理TextAsset/19,438,731B，正式StarfallOffline/arena-assets/134405862109014364全SHA已核，旧arena-solver-research/native-assets研究件保留。宿主规范化件插54不能投原VM，官方物理raw才可。两模块ABI通过不等于整局通过。
- 竞技候选8bb64559894ae61a04318438359d7dc9f78c135c（代码5f96073）完成125聚焦/421标准0skip，但独立Needs fixes：旧SetViewAsync接管新窗、已提交重试离布阵仍首播、坏索引遮有效战报。候选未部署。修复简报2026-12-08-arena-practice-chain-fixes.md已写，等当前DNS生产者交固定提交后由单一修复者实施，随后回同reviewer。原计次/排位运营仍暂挂，不能另造五次新配额。根提交--only明确文档，勿收代理暂存区。
- 独立只读完成：outputs/codex-world-boss-runtime-evidence.md六场原场景34自然局，同步/分批及原Schema往返一致，最长2206帧/阶段3；原totalDamage取leftTotalDamage，不用明细和替代。阶段4–7未自然到达，世界BOSS未生产实现。outputs/codex-final-install-contracts.md区分现有UID2000布置/冷启与全新无root安装/导入；后者尚未验收，不擅增全程手机首装门槛。
- 竞技宿主修复4e611eb已独立Approved/110聚焦0skip，原APK已部署46文件627933B和341原模块全SHA，普通UID2000/新PID39944/arena-practice-native槽611。原真实10112/1902和拖卡204已验，但1414被拒空框；原Formation先初始化再原Arena.OnClose，后者ui.leave误清scope。原Popup只是隐藏Form，GetWindow还在；inList含已关导航记录。见codex-arena-native-lifecycle-diagnosis.md与新修复简报2026-12-08-arena-native-lifecycle-fix-task.md，尚未开战/结算/localArena账本。
- 原DNS的EDNS修复c619508（代码79e2648）独立Approved，Java10/10/4.14s与独立DO探针通过，新只读APK b15e7443…45596B/同b458ed签名/原534B；未安装，原无上游/飞行冷启待验。初版421标准229.10s保留，未把它称新修复全量。
- WorldBoss实现者已按依赖冻结，主树12个半成品文件保留无stash/回退/提交；交接build/codex-world-boss-implementation-handoff.md含当前测试参数未接齐处。根将建固定提交隔离工作树，先修Arena原生生命周期，不混入这些未审改动，再让WorldBoss续作。
- 后续世界BOSS任务docs/superpowers/plans/2026-12-08-world-boss-original-battle-task.md已按六场原证据写就，排在前置任务后。原实时34、冻结九期明确选择、真实最高伤害和当时阵容/完整报告；日奖/原分位邮件仍缺证，不套竞技求解器。guild_original_contracts只读公会现有状态/原合同，未启动公会生产。
- 根已准备build/codex-resume-20261208/arena-practice-native-observer.lua，仅限arena-practice-native研究槽、原MsgWaiter注册时抓真实request bytes，Lua语法检查通过；尚未部署/调用。新竞技工作树不能提前推设备。
- 当前Arena原机首次失败研究已安排恢复全部Net/Waiter/FloatWarn和额外生命周期观察器，终止标记ARENA_NATIVE_LIFECYCLE_RESEARCH_STOPPED必须读后确认。不能注入scope绕过失败。源calibration606和正式509/Mini1613/Mini2629/音乐614在升级前逐字节保全。后续升级保留当前研究611，勿再用初始化脚本覆盖或重置。两项本轮Minor（防守level/静态coverage判据）继续跟踪。
- DNS原设备回退APK已普通UID2000只读备份到build/codex-local-dns-native/installed-before-local-dns.apk，45595B/SHA256c949797d54ee1641b489ecac4ec12b16e46bfa1ce5ae83d60603ed95f0ebcd35；旧DEX仍为上游实现。未审初版82f50候选另存45596B/640bf0bb…，两包签名证书SHA256同为b458ed569783d5ffadb2502f93930011cf5b2e4e6bc0b53ddf7cea5b21220abb。未安装/未改网络。

## 当前目标与路线

完整原手游、最终安卓独立离线，支持原账号归档导入和新建本地档。用户已选择先保留官方完整原 APK，优先跑通离线；小 APK 与原生扩展路线暂缓，不能当成已交付成果。

当前原则是先取得真实原版基线，再做最少修改。官方 APK、原配置和原 Data 清单不修改；除已验证的 LoginScriptList 外置 stub 外，其余 AB 不修改，离线逻辑放在外置 Lua 与独立存档中。用户纠正记录见 `CORRECTIONS.md`。

## 已完成的基线

- 官方完整客户端为 `resources/clients/mumu-official-2.0.0-build23.apk`，1,703,386,193 字节，MD5 `7ad4e2527ab17cbdcaeaac0a54b65b49`，2.0.0/build23，含 1,442,004,298 字节原始 `playerassets.assets`。
- 完整 CDN 快照位于 `resources/134405862109014364/`，此前已复核 13,058/13,058 个 bundle、3,670,234,339 字节、缺失 0、损坏 0。
- `tools/android_resources.py` 和测试已实现原卷＋非 packed 增量导入、续传、MD5 校验与冲突隔离。正确暂存为 `build/device-staging-cdn/`：11 个 PlayerAssets 文件、7,523 个非 packed AB、5 个版本/目录文件，共 7,539 个文件。
- **版本文件必须保留 CDN 原始字节**：`resources/134405862109014364/versions-cdn.json` 为 367 字节，MD5 `7f339db6e8889d6f27d2eaaebeb78596`。旧 `versions.json` 是 577 字节的格式化元数据，曾被原更新器判为无效并清掉缓存；导入器已强制校验官方 size/hash。
- 官方完整 APK 已实际显示更新界面、语音选择和短信/Tap 登录界面。证据：`outputs/device-pristine-online.png`、`outputs/device-pristine-after-voice.png`。没有输入或使用真实账号，未进入真实账号主城。
- 阻断游戏 UID 网络后，原包仍能初始化并显示“更新版本信息失败，请检查网络设置”，并非直接崩溃。证据：`outputs/device-pristine-network-blocked.png`。首次更新检查和短信/Tap 登录是明确的联网依赖。
- 静态元数据确认 `xasset.Assets.Updatable` 与 `SDKManager.UseSDK` 都有 setter，可以尝试由外置 Lua 在运行时关闭更新和 SDK 登录，不需要重写游戏。

## 外置 Lua 与真实归档（已实测）

- 官方完整签名 APK 未修改。唯一 AB 改动是外置 `a3823a6ad7a5012068c80df2e86ebe11.bundle` 的 LoginScriptList 明文 stub，bundle 仍为 7,897,630 字节；原 Data 清单未改。补丁位于 `outputs/offline-original-format/`，设备原 bundle 已备份。
- `files/o` 加载 `patches/offline.lua`，运行时关闭更新和 SDK 登录，再加载外置 Lua。启动阶段写入 `offline_boot_trace.txt`，异常写入 `offline_boot_error.txt`，不再以进程存活冒充功能成功。
- 用户提供了 test 同账号的新令牌，只读请求已成功执行 EnterGame、GetAllCards、GetSceneInfo、GetChapterStage；没有战斗、领奖、抽卡或账号修改，没有改 Bot 配置或服务。令牌与原始个人回包仅在 `profiles/private/`，不得进入聊天、源码或普通日志。
- 真实主线为 `50000103 / 50110307`，`curChapterInfo.chapterId=50000103`，含 6 个节点，`stageOpenProgress=50110307`。真实爬塔为 `50000202 / 50120201`。第一章 `50000101` 的真实回包含 `50110101` 至 `50110109`，开放进度为 `50110109`。
- 真实卡牌共 41 张，每张均有属性表。原客户端成员列表和详情页已显示真实角色、技能及攻击/防御/生命数值，没有此前的属性 nil 错误。
- `OfflineArchive.lua` 保留原始 protobuf 字节，使用独立 `archive` 存档；补充场景只增加缺失项，不覆盖已有角色或进度。`OfflineProfile.lua` 已在存档边界修复稀疏数字键被原 `Json.lua` 展开为超长数组的问题，并验证 64 位卡牌 UID、数字键和字符串数字键往返保持。
- `GetLimitChallengeInfoReq` 的真实错误码为 `6201 = RC_ACTIVITY_NOT_EXIST`，本地按无活动处理，未伪造活动数据。
- 实测证据：`outputs/device-archive-real-home.png`、`outputs/device-archive-card-attributes.png`、`outputs/device-archive-chapter-map.png`。旅程显示第 3 章“意外灾祸”，当前第 07 节点“失约之人”，与真实 `50110307` 一致。

## 战斗与断网验收（本轮已完成）

- 独立 `default` 研究档复用真实第一章结构，但不导入真实角色或卡牌。真实 `archive` 档在研究期间哈希不变，结束后已恢复为当前槽位；研究用 `profile-slot.txt` 已移除，临时验收加载器已恢复。
- 原客户端 Prepare/Challenge 均成功。50110102 的实际安卓战斗数据为 **186 帧、玩家伤害 962**，与同版参考一致；体力 100→95，首通材料入账，角色经验为 5，进度前进到 50110103，爬塔数据保留。
- `outputs/offline-battle-acceptance.txt` 为 `status=OK`：重启后从磁盘恢复存档，同一 seqId 再次结算不改变体力、材料、经验、关卡或已处理战斗数量。
- 带请求日志的 HTTPS 镜像已多次收到游戏的 `GET /Android/UpdateInfo/updateinfo.json` 并返回 200。验收时游戏除本机镜像外的出站被拒绝，CDN 域名通过可撤销 hosts 绑定稳定指向本机镜像；不是只靠进程存活判断成功。
- 证据：`outputs/device-research-battle-start.png`、`outputs/device-research-restored-home.png`、`outputs/device-archive-final-home.png`、上述验收文本与 `outputs/offline-mirror-requests.jsonl`。

## 尚未完成与路线边界

- 当前扩展归档已经接入原客户端，但只是本地规则与长期事务的起点，**不是整个游戏已完成**。296 个真实客户端请求中现有 67 个有本地处理器，仍有 229 个没有实现；台账 `outputs/rpc-coverage.json` 已重新生成，支持 `--module NAME=PATH` 统计独立模块。
- 老玩家模式已放开功能入口，不代表各系统规则已完成。编队、卡牌升级/突破/技能、体力购买、商店购买、日常领奖和徽章穿戴/升级已实机验收；抽卡、通用编队战斗、探索、肉鸽、全部历史活动、竞技、公会、世界 BOSS 和新玩家流程仍需逐项实现与实机验收。
- 已结束活动、AI 阵容和本地榜必须明确标为历史/离线模拟；真实支付不得返回虚假成功，不得冒充真人联机或真实排行。
- 50110102 纵切通过不等于全部关卡可用。当前战斗仍是 fixture 驱动，需要按真实配置实现通用怪物组和多人编队。
- 最终安装器与一键导入流程尚未交付。伴侣应用仍安装在开发设备上供后续联调，最终验收后还要测试撤销 VPN、停止和卸载并清理授权。
- 不再使用 3.79GB 全量内置 APK、修改原 `playerassets.json`、修改原 `libil2cpp.so`、ComponentFactory 小入口或 Frida。小包和原生扩展不是当前交付路线。

## 无主机冷启动与扩展归档验收（2026-12-04 本轮）

- `dev.fallstar.offline.bridge` 仅接管游戏包名，SNI 白名单仅 `elpis.17995cdn.com:443`，转发至设备 `127.0.0.1:18443`；UDP DNS 通过 `protect()` 走系统上游，非目标 TLS 快速拒绝。冻结 `updateinfo.json` 为 534 字节，SHA256=`455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836`。
- 伴侣 8 个 Java 主机测试套件和 APK 构建通过。三次连续冷启动均有新游戏 PID=17522、20074、22642，分别在 17:10:45、17:12:02、17:12:56 收到本机版本请求，均进入原客户端真实账号主城。证据 `outputs/companion-manual-third-current.png`、`outputs/companion-cold-verified-2.png`、`outputs/companion-cold-verified-3.png`；完整启动前日志已保存，旧脚本计数失败没有被当成服务失败。
- 验证及重启恢复后 ADB 为 `uid=2000(shell)`，无电脑镜像、无新增 CA、无系统 hosts 修改。当前 `/etc/hosts` 仅 localhost，系统 http_proxy=null。未修改官方 APK 签名、Data 清单或原生库。
- 扩展归档 30 个 `.pb` 与 3 个 Lua 已逐文件校验部署，未直接覆盖 `profile.json`。首次实测发现旧默认 100 体力和空 badges 阻碍真实数据落盘；已加 legacy 迁移测试并修复。`archiveExtendedImported` 只控制一次性迁移，后续导入只补缺且 dirty 字段绝不回退。
- 真实存档已核对：41 张卡牌、56 种物品、184 体力、23 个徽章、42 项卡牌时装、17 条引导、101 个卡池、3 家商店和 4 份章节；真实编队响应为空，故 teams=0，不虚构编队。人物、卡牌与 `50000103 / 50110307` 场景在导入前后保持一致。
- 原 UI 已实际打开徽章、普通星辉交易、第三章地图；商店显示真实限购/刷新数据，第三章显示 07“失约之人”。截图 `outputs/device-extended-badges.png`、`outputs/device-extended-shop-normal.png`、`outputs/device-extended-chapter-map.png`。
- 不部署新文件再次重启后，actor/cardList/sceneInfos/items/badges/chapters 等 27 类字段逐项一致；重新进入真实主城，`handlerError` 为 0。截图 `outputs/device-extended-restart-home.png`，轨迹 `outputs/device-extended-restart-trace.txt`。
- 战斗物品消耗/奖励会设置 itemsDirty，首通保存 chapters 并设置 chapterDirty；selfDetail 在真实胜场/击杀基础上增量更新，重复结算不重复累计。原客户端 BattleControl 的 `battleData.killMobCount` 已核实为击杀来源。
- 通用 `settle_once(key, mutator)` 已实现并保留旧战斗幂等兼容；通用回执保存首次结果，支持重复请求、异常回滚、写入中断后的备份恢复和禁止嵌套。7 项存档/战斗/归档/启动专项测试与全量 162 项均通过；尚未把全部经济处理器接入此事务。

## 编队、通用事务与升级实机验收（2026-12-04 后续）

- `OfflineTeam` 实现 SetCardTeam/ChangeCardTeamName；校验 1..8 队、BaseFixed 70010008=20 卡上限、拥有卡、重复卡与重名。空 cardIds 按原客户端 DeleteTeam/清空编辑允许，不是缺失字段的空请求。写入返回完整 teamInfo，并设置 teamsDirty。
- 原 UI 实际选择芙蕾雅并保存编队：`teamId=1 / cardId=10000117`，`SetCardTeamRsp` 正常、teamsDirty=true，重启后队伍和回执均恢复。截图 `outputs/device-team-saved.png`。改名弹窗可输入文字，但确认请求尚未实机发出；改名的协议/事务测试通过，**不把该项列为实机验收完成**。
- `OfflineGrowth` 实现 LevelupCard 与 ChangeCardFashion：按 BaseCardLevelUpCost 和 BaseItem 扣经验材料与金币，按 itemUid 扣指定堆，返回 basic 增量、全量 attributes 与单调 syncKey。时装校验 BaseFashion.card_id，禁止跨角色穿戴。
- 真实 41 张卡的战力公式离线回归：39 张无徽章卡按 `floor(sum(attr*BaseAttribute.power)/10000)` 全部一致；另 2 张加入 badgeAttributes 后也一致，共 41/41。CardData.CalculatorCardAttr 分别生成不含徽章的下发属性与含徽章的战力属性。
- 原 UI 对瓦莱沙（回包 cardId=10000108）单击一次提升：等级 2→3、exp=0、power 881→887，材料与金币各扣 110；独立属性权重计算同为 887，事务 `growth:LevelupCardReq:1:51`，cardsDirty/itemsDirty=true。截图 `outputs/device-growth-level-up.png`。初次核验误选 10000119 曾造成“未升级”假象，已按真实回包 ID 纠正，不是游戏扣费失败。
- 网络 sequence 会在重启后重置，不能单独作永久幂等键。Bootstrap 每次启动将 `transactionSession` 单调加一并传入 Team/Growth；键含 session+sequence。同会话重发返回首次结果，新会话合法操作不被吞。
- 第二次启动 session=2 后，以同样的序号 48 保存编队，写入 `team:SetCardTeamReq:2:48` 而非旧回执；队伍变为 `[10000117,10000108]`，截图 `outputs/device-team-second-session-saved.png`。真实轨迹 `outputs/device-growth-session-two-trace.txt` 无 handlerError，部署后 ADB 已恢复 uid=2000(shell)。

## 经济、任务与徽章实机验收（2026-12-04 后续）

- `OfflineTime` 以 UTC+8 05:00 计算真实下一日界，登录/心跳不再固定 now+86400。`OfflineEnergy` 实现恢复信息、购买和体力药兑换；恢复速率取 BaseFixed 70010002=360，溢出上限 1650，购买阶梯 BaseBuyTime type=1 共8次。启动和请求前同步恢复，购买/兑换走统一事务。
- 体力面板完整可用。两次购买结果：184→284→384，绑定钻石1190→1130→1050，购买次数0→2；第二次价格80符合阶梯。首次发现存档已变但原面板不刷新，已在Bootstrap按revision调用ActorData.SaveItemData并发送E_MSG_ITEM_CHANGE；第二次面板立即显示384/1050/剩余6次。截图 `outputs/device-energy-buy-updated.png`。
- 普通星辉交易购买 gridId=23010103：星辉246→231，金币507465→512465，商品boughtNum=1，出现获得物资界面，事务 `shop:BuyShopGoodsReq:8:72`。截图 `outputs/device-shop-after-buy.png`。购买处理器同时写shopDirty/itemsDirty。
- 日常任务完成 `taskId=70053010`：登录1/1提交后state=2，角色经验50→130，日活跃点20、总活跃点120→140。继续领取20点日目标70071001，角色经验→150，钻石+20、金币+1000，dailyRewards已记录。两个事务 `task:CommonTaskRewardReq:8:139` 与 `:142`，均走本地存档，无线上领奖。截图 `outputs/device-daily-target-dialog.png`。
- 安妮斯（cardId=10000118）普通技能41011118从1→2，消耗技能书1个；当前档无属性变化，战力1231不变。随后突破档0→1，消耗3000金币与21030501/21020005各2个，战力1231→1327，独立BaseAttribute权重计算同为1327，cardSyncKey递增到3。截图 `outputs/device-annisi-breach-complete.png`。
- 芙蕾雅佩戴真实未穿戴徽章 UID=439976280859913460，写入wearBadgeUids/wearCardId与badgeAttributes；WearBadgeRsp字段与同步正确。徽章从0级升1级，经验510消耗后余90，costGold=600，磨石21010102从150→148，芙蕾雅战力1957→2278；按原百分比后加固定值公式核验一致。截图 `outputs/device-badge-levelup-complete-2.png`。
- `OfflineGrowth` 已含普通/连续觉醒，`OfflineBadges` 已含穿/卸/升级/锁定，均有真实OfflineProfile事务测试。`OfflineTasks` 支持真实领奖/日目标/总目标、可复现替换与日重置；后续其他玩法事件需接入record_event，未识别条件不伪造进度。
- 伴侣新增“启动游戏”按钮、显式包可见性queries和已验证Launcher Activity回退，实际按钮与重复启动均收到本机版本请求并进入主城。Java主机测试为9个套件，证据 `outputs/companion-launch-button-debug.png`。
- `OfflineGacha` 与通用多人/怪物组战斗正在实现，不能视为完成。当前台账为296个真实调用中67个有处理器、229个未实现。原50110102仍只是fixture纵切；新通用实现需另过真实配置与实机验收。

## 测试与设备状态

- 最新相关组合测试 **18 项通过**，覆盖体力、商店、任务、成长、徽章、启动与覆盖台账。上一次全量回归其余 **167 项通过**，抽卡开发中的新测试尚未完成，当前不把全量测试宣称为全绿。
- MuMu 为 Android 15，ADB `127.0.0.1:16384`；官方完整签名 APK 保持安装，当前为真实 `archive` 档，ADB 已恢复非 root。
- 临时 hosts/NAT/测试 CA 未重新启用。伴侣 VPN 保持运行供开发，不视为最终交付清理已完成。没有进行线上战斗、领奖、抽卡、购买或 Bot 配置修改。

## 下一步

1. 逐项实现物品/体力、编队、卡牌与徽章养成、任务、签到、本地商店与带保底的本地抽卡；全部写操作接入统一事务，真实支付明确禁用。
2. 已实现 05:00 日界与体力恢复；继续补购买/任务/商店重置边界、体力药实机兑换、签到、邮件和本地抽卡，明确模拟规则不可冒充服务端证明。
3. 从真实配置构造多人编队与怪物组，扩展通用战斗；随后实现探索、肉鸽、全部历史活动及明确标注的本地多人模拟。
4. 最终补齐可选新玩家流程、安装/升级/存档导入和全功能实机验收。

## 研究视频合并与校验（2026-12-04 完成）

- `tools/research_videos.py` + `tests/test_research_videos.py`（25 项测试，先 RED 后 GREEN）：按 `Pnn` 前缀配对视频/音频/info.json，校验预期 P 数、ffmpeg -i 时长（±2s）与双流。配对回归点：`video.with_suffix('.m4a')` 只换一次后缀；音频格式号与视频不同（f30280），按分 P 前缀 glob 兜底，旧的双 with_suffix 会产生 `P01.m4a`。
- 15/15 分 P 已用 `ffmpeg -map 0:v:0 -map 1:a:0 -c copy` 合并为 `Pnn.merged.mp4`（不重编码，已存在则跳过不覆盖），逐 P 校验全部通过，`resources/research-videos/manifest.json` 的 `complete=true`，含来源、原始/合并文件字节数、SHA256、时长与工具版本（ffmpeg 2026-07-23-git-80eb9e99b9，yt-dlp 2026.11.23 wheel SHA256=e9188e0c…75e35）。合并总时长 55,521.8 秒 ≈ 15.42 小时。
- 内容抽帧确认（`build/research-frames/`）：剧情对话、角色列表（汐/烈风等）、猎影突破系统界面，含游戏版本串与 bilibili 水印，确为《星落》真实游戏录像，非错误媒体。
- 原始分 P 文件全部保留；ffmpeg 用 `<WORKSPACE>/XL/xl_updata_tool/tools/SpineViewer/ffmpeg.exe`，无 ffprobe。
- 视频合并当时的 `archive_seed` 失败已在后续扩展归档工作中修复；最新测试数量与待验范围以“测试与设备状态”一节为准。

## 2026-12-07 最新进度：真实多人战斗、失败恢复与本地公会

此前各节是截至当时的开发历史；当前覆盖数和验收范围以本节为准。完整游戏仍未完成，不把局部纵切当作全部系统完成。

- 真实客户端请求覆盖台账已更新为 **296 个调用中 74 个本地处理器、222 个未实现**：`outputs/rpc-coverage.json`。`OfflineGuild` 已加入 `patches/offline.lua` 和 `OfflineBootstrap`，不是仅有独立文件。公会战、真人成员、真实排行仍未实现，不允许伪造。
- `GetStagePrepareInfoRsp` 已按当前请求覆盖 `stageId/sceneType`，解决旧备战元数据导致当前关编队不打开的问题；战斗专项回归 **5 项通过**。
- 原 Formation 源码要求底部卡牌向上拖动到合法格，普通编队不会自动调用 `SaveStagePrepareInfoReq`，开始战斗直接携带 `cardUid2Pos`。已用连续真实触摸完成双人编队，人数 2/8；证据 `outputs/device-ui-probe-agent.png`、`outputs/device-ui-probe-gesture-evidence.txt`。
- 原客户端真实关卡 `50110307` 已完成一次双人实战：`PrepareBattleReq/ChallengeStageReq` 均成功，两个真实角色站位 203/501，怪物组 50210304。结果为失败，`battleData.totalFrame=740`、`killMobCount=0`，我方伤害 112/3586，双方均有真实伤害与死亡帧；没有首通奖励、没有推进到 50110308，不能把这场称作通关。证据 `outputs/device-battle-two-card-fight.png`、`outputs/device-battle-two-card-result.png`、`outputs/device-battle-two-card-trace.txt`。
- 体力物品是 `21000004`，不是 `21000001`（钻石）。本关 `BaseStage.cost="1:21000004:15"`，实机体力 444→429；结算不再扣第二次。曾把钻石误当体力，核对真实配置后已排除，未据此改代码。
- 恢复正式外置加载器并冷启动后，失败结果、processed_battles、challengeCount、备战、体力、原关进度均一致；证据 `build/profile.two-card-battle-result.json` 与 `build/profile.two-card-battle-restarted.json`。真实首通推进与重放验证仍待完成。
- 临时 UI 诊断曾提前 require FormationWindow，导致 UI 包未加载时缓存空 URL；另一次诊断语法错误也来自临时脚本，不是原包非联网功能故障。问题已定位，临时加载器、探针和自动打开动作均已从设备移除，正式 loader 已恢复。官方 APK 签名、原 Data 清单和原生库未修改。
- 终端把部分中文显示成乱码，不是存档编码损坏：真实存档 `guildLocal.notice` 与“离线本地公会，无真人成员”的 UTF-8 字节完全一致，Json 编解码往返一致，未修改序列化代码。
- 本地公会只实现三个只读入口和既有签到，不是完整公会系统。保留真实公会名与本人，guildLocal 明确 `localSimulation=true`，成员 isOnline=false，公告明确无真人成员。原主页和七天馈礼页均已打开，截图 `outputs/device-guild-entry-local.png`、`outputs/device-guild-supply-local-ready.png`。
- 公会签到实际入账 2000 金币（508455→510455），`signStat=10001/allDay=1/isTodaySignIn=true`，事务 `sign:ActorSignInReq:24:61:day=2026-12-07`。已领取卡片重复点击没有新增 ActorSignInReq 或奖励；重启后第一天显示已领取，事务仍一笔、金币不变，公告未损坏。证据 `outputs/device-guild-sign-restart-claimed.png`、`outputs/device-guild-sign-restart-trace.txt`。
- 公会接入、启动、覆盖相关测试 **18 项通过**。
- 原“快速上阵”已生成 8 人真实编队并完成 `50110307` 首通：`totalFrame=1049`、`killMobCount=6`，首通奖励 200 钻石、15 经验、700 个 21010001、1400 金币；第二次扣体力 429→414，进度前进到 `50110308`，challengeCount=2。证据 `outputs/device-battle-first-clear-full-formation.png`、`outputs/device-battle-first-clear-result.png`、`outputs/device-battle-first-clear-trace.txt`。
- 同一 `seqId=2` 使用真实原战斗数据调用设备中的原 `OfflineBattle.ChallengeStageReq`，返回相同首通回执，`profileUnchanged=true`，revision 前后均为 115，processedBattleCount=2；证据 `outputs/offline-battle-replay-report.txt`。恢复正式 loader 再次冷启动后，战斗结果、备战、进度、签到、公会、货币字段全部一致；ADB 已恢复 `uid=2000(shell)`。证据 `outputs/device-battle-replay-restored-home.png`、`build/profile.battle-replay-restored.json`。
- `50110308` 已在原 UI 用 8 人编队和新怪物组 `50210305`、地图 `10603` 完成真实首通：`totalFrame=1041`、`killMobCount=6`，体力 414→399，进度到 `50110309`。证据 `outputs/device-stage-eight-result.png`、`outputs/device-stage-eight-trace.txt`。`tests/lua/offline_battle_general_test.lua` 新增 S8 确定性回归，覆盖怪物配置、同种子重放、首通与体力。回归中曾误用小于 10000 的合成 UID，触发 BattleScene 地图格/角色 UID 命名冲突；已改用合法 UID，未修改原战斗逻辑。
- `50110308` 冷启动后战斗结果、备战、进度、角色、签到、公会和物品均一致，原 UI 已回到主城；ADB 为非 root。证据 `outputs/device-stage-eight-restarted-home.png`、`build/profile.stage-eight-restarted.json`。
- 最新全量标准测试 **173 passed in 64.28s**。测试通过不代表所有玩法已实现，剩余大量 RPC 与系统仍需完成。
- `50110309` 已在原 UI 首通：721 帧、击杀 5，进入章末剧情节点 `50110310`。`type=3` 原流程是剧情结束后直接 `ChallengeStageReq`，没有 `seqId/battleData`；`OfflineBattle` 已实现独立剧情事务，扣体力、首通奖励、完成记录与重放均使用同一存档，不虚构战斗数据。普通 Prepare 对剧情关仍明确拒绝。
- `FinishPlotReq` 已实现：`plotIdLst`、`plotsDirty`、奖励对话去重与事务持久化；`BasePlotReward` 不会静默吞奖励。第三章 `10304` 已在原 UI 播放并完成，真实请求 `FinishPlotReq` 后接 `ChallengeStageReq`，首通奖励正确，体力 384→369。证据 `outputs/device-plot-10304-playing.png`、`outputs/device-plot-10304-trace.txt`、`build/profile.plot-10304-result.json`。
- 章末按 `BaseChapter.next` 推进下一章及首关，而非停在旧章 `currentStage=0`；普通战斗与剧情共用推进函数，旧完成档在启动时迁移但不重发奖励。实测已解锁 `50000104 / 50110401`，旧章 10 个节点记录完整，体力、钻石、经验、剧情列表均不重复，原 UI 显示第四章首节点。证据 `outputs/device-chapter-four-unlocked.png`、`outputs/device-chapter-four-map-ready.png`、`build/profile.chapter-migrated.json`。不存在单独的 `ChangeChapterReq`，未虚构协议。
- 本地未实现请求原先复用服务器 `-1`，可能显示误导性的账号提示。现仅该分支改为专用 `-1000` 并显示“离线功能尚未实现：请求名”，真实业务错误码不变；未返回 `RC_ACTOR_BANNED(5801)`，不能把该提示当成真实封禁。设备已显示本地原因，见 `outputs/device-offline-error-message.png`。
- 最新全量标准测试 **173 passed in 55.97s**。当前覆盖台账 **75 个已接入、221 个未实现**；剧情专项、真实配置和迁移回归均通过，ADB 为非 root。
- 下一步：多波战斗、探索、肉鸽、全部历史活动、明确标注的本地多人模拟和可选新玩家流程；最后进行多存档、安装导入、全功能验收和清理。

## 2026-12-07 本地重建远征（首个双波关卡已验收，完整玩法未完成）

- 当前台账为 **296 个客户端实际请求中 76 个本地处理器、220 个未实现**，`outputs/rpc-coverage.json` 已重新生成；`OfflineExpedition` 已接入加载器、Bootstrap 和 Battle。最新全量标准测试 **176 passed in 57.67s**。
- 本地重建远征不是线上原始协议或原始关卡复原：复用真实普通战斗、怪物组、地图与战斗内核，第一波 4 人、第二波 6 人。独立保存 expeditionPrepare/runs/results，不套主线首通奖励，不修改主线进度。原主线章节仍保留 9 场；本地使用独立内存章节 50900101–50900104，每章三场真实战斗，带有 localSimulation/reconstructedFrom 标记，不改 APK 或配置文件。
- 原 ExpeditionBattleChoiceWindow 固定四章且每章只有 Tips1–Tips3。直接复用主线九场会缺 Tips4–Tips9，导致 `playing=true` 无法点击；实测证据为 `outputs/offline-expedition-choice-result.txt`。改为本地四章十二场后，实测 `playing=false/stages=3`，第 I 节点可打开双波备战。
- 原 FormationMgr 会用 BaseStage.chapter_type 覆盖 sceneType。现仅在调用原函数的同步区间内使用 chapter_type=6 的独立副本，随后恢复原对象；FormationWindow 的选卡接口只在本地远征过滤另一波 UID，普通编队保持原逻辑。回归覆盖双向过滤、sceneType=6 和 chapter_type 恢复。
- 原 UI 两波分别快速上阵 4/4、6/6，实际 `seqId=5` 的两波 UID 交集为空。第一波地图 10408、怪物组 50210101，196 帧、击杀 3；第二波地图 10603、怪物组 50210102，190 帧、击杀 4。体力 369→359，两波均胜利，FirstItemDrops 为空，远征一条记录并推进到 50110104，结算章节为本地 50900101。截图 `outputs/device-expedition-filtered-wave-one.png`、`device-expedition-filtered-wave-two.png`、`device-expedition-battle-wave-one.png`、`device-expedition-two-wave-result.png`。
- 同一真实 seqId 的两波结算在设备冷启动后重放，revision、体力、经验、记录和主线均不变：`outputs/offline-expedition-replay-report.txt`，`profileUnchanged=true`。恢复正式 loader 再次正常冷启动，体力仍为 359、记录 1 条、curStage=50110104；expeditionRuns/results、主线 sceneInfos、角色经验和公会数据与重启前一致。证据 `build/profile.expedition-final-restart.json`、`outputs/device-expedition-final-home.png`。原选关页已开放第 II 节点，截图 `outputs/device-expedition-replay-verified.png`。
- 这只是**首个本地重建双波关卡的验收**，其余十场、完整周期、奖励页及正式探索入口尚未验收/实现。`GetExpeditionRewardReq` 未实现，不虚构 BaseExpeditionReward 中不存在的物品奖励字段；本地完成判定改为十二场记录齐全，不能再用零星条件误判“本期已通关”。
- 新满级账号令牌仅存于 `profiles/private/full-level-20261207.auth.json`，不在源码或普通日志输出。既有解析器确认 appId、渠道、设备、openId 和有效期字段一致，但只读认证仍返回 `AUTH_REJECTED`，没有取得满级账号回包，也没有覆盖当前离线档。`tools/account_archive.py` 扩展为 32 个受限只读请求（含 GetExpeditionInfoReq）并支持 `--credentials-file`，相关 13 项测试通过；不能把认证失败归因于账号等级或继续盲目重试。
- 原主城“深渊探索”通过 `AbyssExploreMgr.Enter` 请求 `GetManorInfoReq`，再进入探索地图中的远征事件点。设备日志明确记录 `unimplemented GetManorInfoReq`，因此正常探索入口尚未打通，不是原包无故失效。证据 `outputs/device-expedition-current-trace.txt`。临时诊断仅用于验证原远征 UI，不是正式入口。
- 设备部署前已备份 loader、Lua 与 `profile.json` 到 `build/device-lua-backup-before-expedition/`。正式 loader 已恢复为含 OfflineExpedition 的当前源码，诊断模块、o.release.lua 与标记均已删除，ADB 为 uid=2000(shell)。下一步实现探索地图、GetManorInfoReq 与正式远征入口，再继续其余本地远征节点和其他玩法；整个游戏仍未完成。

## 2026-12-07 原探索、原 UI 抽卡、本地邮件与存档性能验收

- `OfflineExploration` 已提供本地事件 `76900001`、位置记录 `75900001`，真实地图 `75000001` 和出生坐标 `-3:-31` 已打开；小地图 playerflag、潮汐 sceneType、霜冻初始字段与排期时间戳已补齐。原“前往本地重建远征”按钮已进入寻幽探秘窗口，证据 `outputs/device-exploration-to-expedition.png`。这只是地图和正式入口验证，探索事件、挂机、潮汐、霜冻完整玩法仍未完成，未知规则留待集中讨论。
- `OfflineGacha` 已在原 UI 完成常驻池 `24000002`、模式 `24001021` 单抽：抽卡券 11→10，欧泊 2170 和源晶 11 不变，保底 11/70→12/70，重复角色希尔转换为闪烁星辉 +7；动画、结果、物资和招募记录均实际打开，重启后记录保留。证据 `outputs/device-local-gacha-result.png`、`outputs/device-local-gacha-records-restarted.png`、`build/profile.before-local-gacha.json`、`build/profile.after-local-gacha.json`。货币配置确认 `21000001=欧泊`、`21000002=源晶`、`21000006=经验`。
- 新增 `OfflineJson` 只替换 `OfflineProfile` 的存档解码，原 APK、原 Json 和原资源不变。此前原纯 Lua Json 在电脑读取同一份约 640KB 存档需约 64 秒，造成反复“卡在加载”的假象；新实现电脑实测约 0.206 秒，设备首次 `store.load()` 约 0.54 秒，完整 Bootstrap 约 3.2 秒。`tests/lua/offline_profile_json_test.lua` 强制通过真实 `new_store("archive").load()` 验证旧存档、64 位 UID、数字键、转义及 Unicode，不依赖伪 JSON 测试桩。
- 本地补给邮件配置为 `offline-resource-pack-v1`，明确非充值、非线上邮件，附件为 120 源晶与 10 张抽卡券。原 `MailWindow.SortMail` 会排除 `expireStamp=-1`，导致最初显示 0/100；现已改用永久邮件的 `expireStamp=0` 并迁移旧状态，UID 未改变。原界面已显示 1/100、正文与两项附件，证据 `outputs/device-local-mail-permanent-list.png`。
- 实际原按钮领取后：源晶 **11→131**、抽卡券 **10→20**、欧泊 **2170 不变**，`fetched=true/read=true`，领取事务仅一笔。重复点击后 revision 与余额不变；正常冷启动后邮件仍显示已领取，三项余额与事务数量保持一致。证据 `outputs/device-local-mail-claimed.png`、`outputs/device-local-mail-currency-home.png`、`outputs/device-local-mail-restarted-claimed.png`、前后 `build/profile.*local-mail*.json`。
- 最新全量标准测试 **180 passed in 73.39s**。生产 loader、OfflineProfile、OfflineJson、OfflineMail 与设备 MD5 一致，临时诊断脚本已移除，ADB 已恢复 `uid=2000(shell)`。当前实际请求覆盖台账为 **296 个请求中 84 个已接入、212 个未实现**，完整游戏仍未完成。
- 下一段实现原礼包配置的本地免费获取，保留领取事务并明确禁用真实支付；不伪造订单或线上充值。随后继续探索、肉鸽、历史活动、明确标注的本地多人模拟与可选新号流程，最后统一评审无法取得真实字段对照的玩法并完成多存档、安装导入和清理验收。

## 2026-12-07 常驻付费礼包本地免费验收

- 新增 `OfflinePurchase`，按真实 `BasePayProduct` 开放常驻 `25000201–25000210` 十个礼包，不把历史活动商品混入常驻列表。奖励支持原配置普通物品、欧泊和源晶；原请求 `GetPurchaseProductsReq/PurchaseBuyReq/PurchaseGetReq` 已接入真实存档与统一事务，`CreatePayOrderReq` 明确拒绝真实支付，不创建订单。
- 商品详情复用原 `ShopGiftTipsWindow`，按真实 `uis.Main.GiftTips1.GiftBuyPrice` 与 `c1Ctr` 显示“本地免费”。设备 UI 调试中发现的错误组件路径已修正，原生成结构 `Message_GiftTips1ByName.lua` 与设备截图均核对；测试桩也使用同一结构，不再只凭模拟 UI 通过。
- 首个真实礼包 `25000201`（新人护航补给包，原价字段 6 元）已在原 UI 显示“本地免费”并领取。原“获得物资”弹出三项配置奖励；磁盘核对 `21090002` 0→1、金币 **516055→536055**、`21010001` **87010→107010**，欧泊 **2170**、源晶 **131** 不变。`localPurchase.limitRecord[25000201]=1`、`isBought=true`、`localFree=true`，`payOrders=nil`，事务仅 `purchase:PurchaseBuyReq:71:54` 一笔。证据 `outputs/device-local-purchase-detail-free.png`、`outputs/device-local-purchase-claimed.png`。
- 使用持久化回执中的真实会话与序号 `71:54` 在设备中重放，`profileUnchanged=true`、`receiptMatches=true`，revision 与物品不变，证据 `outputs/offline-purchase-replay-report.txt`。新会话同序号操作会按限购拒绝，不与旧回执混淆。正常冷启动后余额和唯一回执保持一致，原商城首个礼包从可购位置移至底部并显示“售罄”，证据 `outputs/device-local-purchase-final-sold-out.png`、`build/profile.local-purchase-final-restart.json`。
- 最新全量标准测试 **182 passed in 76.57s**，RPC 台账为 **296 个客户端实际请求中 86 个已接入、210 个未实现**。生产 loader、Bootstrap、OfflinePurchase 与设备 MD5 一致，诊断脚本和日志已从设备移除，ADB 恢复 `uid=2000(shell)`。
- 当前完成的是**常驻付费礼包**的本地免费获取，不代表月卡、首充、阶梯馈礼、充值档位或全部活动权益已完成。后续先补月卡、首充与其他馈礼，再继续探索、肉鸽和历史活动；真实支付与真人排行始终禁用。

## 2026-12-07 月卡与首充本地权益验收

- 新增 `OfflineBenefits` 并与 `OfflinePurchase` 共用存档、事务和物品发放接口。月卡使用真实 `25000101`：原 `BaseWord_cn` 规则明确每次 **31 天**、每日 05:00 重置、未领取的当日奖励不返还；续购按原 `sell_limit_max=62` 门槛增加 31 天，回归覆盖至 93 天。月卡商品详情同样明确显示“本地免费”，不创建订单。
- 原月卡窗口已显示“剩余：31天”，点击今日奖励后实际获得 **150 欧泊 + 2 个 `21110003`**。本次实时存档欧泊 **90→240**、源晶 **131→137**（含立即 6 源晶）、`21110003` **0→2**；新限时物品到期时间为发放后 7 天（1796648976 + 604800 = 1797253776），已有物品不被强行续期。截图 `outputs/device-local-month-detail.png`、`outputs/device-local-month-daily-ready.png`、`outputs/device-local-month-daily-claimed.png`。
- 首充 `27000100` 复用本地付费权益，按 `BaseGiftReward.days_limit` 和前置奖励逐日开放。原“补给激励”已领取第一天 `27100101`：`21090001` 0→1、`21010001` **107010→112010**，第二天与第三天没有提前发放。重启后原界面显示“今日已领取”。截图 `outputs/device-local-first-gift-ready.png`、`outputs/device-local-first-gift-claimed.png`、`outputs/device-local-first-gift-restarted-claimed.png`。
- 真实回执 `purchase:MonthCardDailyRewardReq:76:69` 与 `purchase:GetGiftRewardReq:76:79` 在设备中重放，`profileUnchanged=true`、`dailyReceiptMatches=true`、`giftReceiptMatches=true`；物品、限时到期时间、月卡天数、首充阶段和 revision 均不变，证据 `outputs/offline-benefits-replay-report.txt`。正常重启后月卡仍为 31 天、当日已领取，首充仅第一天完成，两个事务各一笔，前后存档见 `build/profile.*benefits*.json`。
- 最新全量标准测试 **182 passed in 74.54s**，RPC 台账为 **296 个实际请求中 88 个已接入、208 个未实现**。月卡 31 天、续购、三日首充、每日重置、限时物品、重放和重启均有真实配置回归；生产 loader、OfflinePurchase、OfflineBenefits 与设备 MD5 一致，诊断脚本已移除，ADB 恢复 `uid=2000(shell)`。
- 月卡文案中的营地经验 +10% 需要在探索挂机实现时接入，**当前不宣称该加成已完成**；其他馈礼、充值档位、限时活动权益及整个游戏仍未完成。后续继续其他馈礼与探索事件、挂机、潮汐和霜冻，真实支付始终禁用。

## 2026-12-07 每日免费赠礼与普通物品礼包验收

- `OfflineBenefits` 新增 `BuyGiftReq`，按真实 `BaseGift` 处理普通物品赠礼：每日限购一次（sell_limit_type=1）与永久限购一次（type=4）、等级条件、前置赠礼、游戏内货币消耗和奖励 DropTuple。零成本 `27000301` 可领取并解锁原组下一档 `27000302`，未满足前置条件的 `27000303` 会拒绝；重复领取不重复发奖。
- 原“咕咕的赠礼”（`27000502`）已实际领取 **20 欧泊**，实时余额 **240→260**，事务 `purchase:BuyGiftReq:79:52` 一笔，`lastClaimDay=20794`。截图 `outputs/device-local-free-gift-claimed.png`。
- 设备重放真实每日赠礼回执，`profileUnchanged=true`、`receiptMatches=true`，revision 与物品不变，证据 `outputs/offline-free-gift-replay-report.txt`。正常重启后余额仍为 260、事务仅一笔，原“特惠商行”不再显示可领取的咕咕赠礼，保留审计记录；截图 `outputs/device-local-free-gift-restarted.png`。
- 原 `ShopWindow.GetClientGift` 回归覆盖领取后的隐藏与次日重新显示。每日记录不删除，按 UTC+8 05:00 日界过滤过期状态，并同步原 `ShopData` 缓存，避免次日永久消失或重复领取。全量标准测试 **182 passed in 68.15s**，RPC 台账为 **296 个请求中 89 个已接入、207 个未实现**。
- 生产 `OfflineBenefits` 与设备 MD5 一致，诊断脚本已移除，ADB 恢复 `uid=2000(shell)`。阶梯馈礼和剩余权益仍待后续；下一段转回探索事件、挂机、潮汐与霜冻，真实支付与伪造联机始终禁用。

## 2026-12-07 首个探索派遣组领奖与常驻事件协议验收

- `OfflineDispatch` 已接入真实 `GetDispatchInfoReq/StartDispatchInfoReq/RewardDispatchInfoReq/CancelDispatchInfoReq`，校验四个不同角色、职业顺序、等级/品质和队伍解锁条件，使用真实 `BaseDispatchTeam/BaseDispatchReward/BaseDispatchLevel`。取消及额外消耗返还、翻倍奖励、升级、重启与同会话序号幂等有专项测试；这只是首个队伍原 UI 验收，**不等于全部探索挂机、商店、潮汐和霜冻已完成**。
- 第一队 `70073301`、奖励 `70075001` 的真实开始回执保留四小时时长，事务 `dispatch:StartDispatchInfoReq:7:87`。仅在 `dispatch-research` 隔离测试档按该时长前移 `overStamp`，生产仍使用 `os.time`，没有立即完成入口或测试时钟注入。原“领取奖励”已打开“探索报告”：50/500 探索经验、4 小时、31 个 `21000025`。磁盘 `dispatch.level=1/exp=50/groups={}`，新增古币 31；`21000022` 没有作为普通物品入账，四个角色经验不变。截图 `outputs/device-dispatch-settlement.png`。
- 原领奖事务 `dispatch:RewardDispatchInfoReq:12:45` 在设备重放后逐项字段相同，`profileUnchanged=true`，revision=99、古币仍为 31。正式 loader 冷启动后仍只有这一笔领奖回执，探索经验和奖励保持。证据 `outputs/offline-dispatch-replay-report.txt`、`build/profile.dispatch-settlement.json`、`build/profile.dispatch-restarted.json`、`outputs/device-dispatch-restarted.png`。
- 常驻事件缺格问题已定位：原 `AbyssExploreMgr.lua:1664` 的本地事件构造没有 `gridId`，随后覆盖同名网络事件；不是坐标或 `BaseManorEvent.site` 缺失。`OfflineExploration` 只对已支持的本地远征入口和派遣入口允许省略 gridId，且要求原配置 `site` 和请求 `mapSubId` 一致；显式错误格、错误子区域、无关事件仍拒绝。回归先复现失败，再通过原 `AbyssExploreService` 请求/响应解析验证；设备原请求回放返回 `gridId=75101103`，不代表地图寻路已全部验收。
- 最新全量标准测试 **184 passed in 79.49s**，覆盖台账仍为 **296 个实际请求中 94 个已接入、202 个未实现**。真实 `archive` 与研究前备份逐字节一致，恢复正式 loader 后只有正常 transactionSession 递增和默认空派遣状态；角色、47 张卡、章节、编队、战斗、权益与非体力物品均未改变，没有测试档角色/奖励混入。测试槽选择和诊断 loader/日志已移除，正式 loader、Bootstrap、Exploration、Dispatch 与设备 SHA256 一致，ADB 已恢复 `uid=2000(shell)`。最终原客户端加载截图 `outputs/device-dispatch-archive-restored.png`。
- 下一步继续其余探索事件与挂机功能、潮汐/霜冻真实战斗及奖励，不让默认开放字段冒充已实现玩法；随后阶梯馈礼、肉鸽、历史活动、本地多人模拟、新号流程和最终安装验收。完整游戏仍未完成。

## 2026-12-08 首次获得角色的即时刷新修复

- 用户反馈新抽卡没有反应。定位到此前只验收了重复角色：本地 `OfflineGacha` 会持久化新角色，但原客户端还依赖 `CardUpdateNotify` 把新卡加入当前 `ActorData/CardData` 缓存；仅写存档不会让当前角色列表立即更新。
- `OfflineBootstrap` 在成功 `DoGachaReq` 的原回包之前发送原 `CardUpdateNotify`（命令 401，`addCardList/delCardUidList/syncKey`），由未经替换的原 `ActorService.DealCardUpdateNotify` 刷新角色缓存、广播 `E_MSG_CARD_CHANGE` 并更新红点；新卡默认时装通过原 `CardData.SaveOneFashion` 同步。已在原运行时存在的 UID 不重复通知、不重复插入，抽卡概率和事务规则未改。
- 回归先证明缺少通知，再覆盖真实原服务消费、64 位 UID、时装和重复通知去重。设备 `gacha-research` 副本用固定测试序列从限定池 `24000092` 实际获得此前未拥有的 `10000224`，事务 `gacha:DoGachaReq:83:45`；运行时角色数 47→48，`runtimeCardVisible=true/uidMatches=true/fashionVisible=true`，不重启即打开雾铃角色详情。证据 `outputs/offline-gacha-probe-report.txt`、`outputs/device-gacha-new-card-details.png`、`outputs/device-gacha-new-card-trace.txt`。固定序列、券和角色名只作用于隔离副本，不是生产概率或正式账号修改。
- 最新全量标准测试 **184 passed in 71.93s**，请求覆盖台账不变，仍为 **296 个请求中 94 个已接入、202 个未实现**。恢复正式 `archive` 后与测试前相比仅正常 `transactionSession` 递增，47 张既有角色、原抽卡状态和物品未改变，没有混入测试角色 `10000224`。正式 loader/Bootstrap 与设备 SHA256 一致，测试槽选择和诊断脚本已移除，ADB 为 `uid=2000(shell)`。
- 当前限定券为 0、欧泊为 140，后续抽卡仍需按原界面补充本地资源；不将余额不足与本次首次获得角色缓存缺陷混为一谈。其余卡池、活动抽卡和完整游戏仍未全部验收，继续后续实施。

## 2026-12-08 Codex 交接核查

- Kimi 最后一轮 01:06:43 由用户中止。`frost-research` 隔离档实机首胜 `50190001`（8 人队、5400 帧、击杀 52、6088 分、57 层），四项目标可领取，第二关解锁。战前后物品、角色和主线一致，新增战斗回执一笔，霜冻领奖回执为零。
- 原界面领奖、实机重放、冷启动后的持久化、正式 `archive` 槽与加载器恢复、临时诊断清理及 ADB 权限恢复，都缺少该轮中止后的凭证。上一轮新卡修复的清理证据早于霜冻测试。正式档战前备份为 `build/profile.before-frost-research.json`，隔离档战后快照为 `build/profile.frost-battle-outcome.json`。
- 当前磁盘台账为 **95 个已接入、201 个未实现，共 296 个实际请求**。本次重算的台账 JSON 与原文件逐项一致，台账相关 **14 项测试通过**。最后一次历史全量测试为 **185 passed in 69.02s**（Kimi 归档主日志第 39120 行）。
- 本次复算官方 APK、13,058 个锁版 CDN 包、7,539 个导入暂存文件及 15 个合并视频的哈希，全部匹配。逐文件盘点基线为 288,236 项。历史步骤、现状和验收缺口见 `KIMI_HANDOFF_2026-12-08.md`，逐文件与逐工具记录见 `KIMI_HANDOFF_INDEX_2026-12-08.zip`。
- 后续维护以当前磁盘和新证据为准。现场核对先确认槽位和权限状态，完整游戏的交付条件仍未达成。

## 2026-12-08 继续维护的工程评审

- 保留已核验的资源、历史证据、存档格式及业务模块。建议优先建立可回滚的源码基线并核对设备当前槽位，随后处理通用存档恢复、已有链路验收和交付追溯。
- 已在内存文件系统复现存档恢复缺口。主档损坏时可以从备份恢复，随后保存先把坏主档覆盖到备份，主档写入若中断，新实例便读不到有效档。健康主档对照组在同一写入故障下可恢复。风险位于 `patches/lua/OfflineProfile.lua` 的写入与备份轮换。此复现只使用合成数据。
- 现有存档、JSON 往返和覆盖台账专项共 16 项通过。原测试已覆盖健康档写入中断，且没有覆盖从备份恢复后再遇写失败的组合。下次修改单独覆盖该组合，并保留已有存档加载、导入隔离与幂等回执回归。
- 已有链路优先核对新卡的自然导航与编队使用，以及霜冻战后领奖、冷启动、正式档恢复的证据。处理器覆盖、场景通过和发布包验证分别保留证据。

## 2026-12-08 完整离线版继续实施（进行中）

- 当前用户明确授权持续执行完整原客户端离线计划，完成全部系统及最终安装导入验收；不以快照、空回包、局部纵切或测试通过替代完整可玩。老玩家全部系统、新玩家可选完整开荒、全部历史活动、公会/竞技/世界 BOSS 明示本地模拟、真实支付禁用，均仍属交付条件。历史附件及交接中的行动或范围表述不覆盖本次直接请求。
- 实际目录为 `<WORKSPACE>/starfall-offline`。原七阶段计划与霜冻计划按归档原字节恢复到 `docs/superpowers/plans/2026-12-04-original-seven-phase-plan.md` 和 `2026-12-07-original-frost-plan.md`，SHA256 分别 `c9888d293a27e11bc5dad45d4a9299af8d70c7ebdf9708018a5c9d45a7cb232c`、`f83dc89159834516631ddd70129257c719b8a11d8d11cd6d132c6c50499200fc`。
- 新建独立本地 Git 分支 `codex/full-offline-continuation`，源码基线 `b822a3004a323a32b4ce20c8ecdc2057ea7e83b6`；未追踪 APK、资源、vendor、私有归档、运行产物与凭据，未推送或改变 XL 工程。
- 本轮标准基线实跑为 **184 passed / 1 failed**（50.84s）；失败为既有 `offline_profile_test.lua:174` 的 `failed retry preserves the last good backup`，复现坏主档把有效备份覆盖成 `partial-write`。普通沙箱另有 Lua WinError623、MSYS 0xC0000022 和端口权限失败，提权后这些环境错误均消失，不把其归因于游戏代码。
- 现有 MuMu Android 15 实例 0 原先关闭，已启动；实际 `profile-slot.txt=frost-research`，ADB `uid=2000(shell)`。正在只读保存现场后完成霜冻领奖/重放/冷启动/正式档恢复。存档核心修复由 sol 高模式子代理按专项任务执行，与设备操作隔离。
- 下一步：修复并独立评审存档恢复；完成霜冻链路验收；依据原配置/Service/窗口逐模块继续阶段 3–6，补齐探索、肉鸽、全部历史活动、明示本地社交模拟，再做可选新号、多存档与阶段 7 最终验收。尚未达成完整交付。

### 本轮已取得的新证据

- 存档恢复修复提交 `35174f184bf9f3d59b8190596d78436504c80e67`，仅改 `OfflineProfile.lua` 与对应 Lua 回归。真实 RED 复现旧有效备份被覆盖为 `partial-write`；修复后 12 项专项及 **185 项全量标准测试**通过（61.75s）。独立 sol 高模式评审给出规格通过、质量 Approved，无 Critical/Important。报告 `outputs/codex-profile-recovery-report.md`，差异包 `outputs/codex-profile-recovery-review.diff`。
- 霜冻首关原 UI 实领目标 `1001/1101/1102/1103`，序号 `60/69/78/85`、session=85；分别通过原 `BuffStageRewardReq`，每笔之后直接重放均 `profileUnchanged=true/receiptMatches=true`，revision=519/520/521/522。合计真实入账 **50 欧泊、30 个 21010103、40000 金币**，原奖励页为 **4/4**；章节目标未满足仍保持 0/1。证据 `outputs/offline-frost-codex-replay-report.txt`、`outputs/device-codex-frost-all-claimed.png`、`build/codex-resume-20261208/frost-all-claimed.json`。
- 旧隔离档 21000015 在本次跨日启动中由20清为0，是 `OfflineTasks` 的 UTC+8 05:00 日活跃点重置，非霜冻领奖扣费。actor/cardList/sceneInfos/chapters/teams 在领奖前后均一致；通用 Battle 初始化会将成功的霜冻 stageInfo 纳入 passedStages，此索引的领域隔离还需专项校正，不能据此把主线通关算新增。
- 存档修复实际部署后的新游戏 PID=5920，设备桥接于 10:56:06 收到 `GET /Android/UpdateInfo/updateinfo.json`。普通 ADB shell 下冷启动、原奖励界面仍为4/4；设备报告为 `status=OK`、四笔旧会话领奖回执和 battleSeq=7 重放均不改档，revision=528，score=6088、buffLayer=57。领奖后与冷启后的 actor/items/cardList/sceneInfos/chapters/teams/passedStages/battleResults/processed_battles 全部一致。报告 `outputs/offline-frost-codex-cold-report.txt`，截图 `outputs/device-codex-frost-cold-claimed.png`，轨迹 `outputs/device-codex-frost-bridge-logcat.txt`。
- 正式档在霜冻测试全程与恢复前备份逐字节一致，SHA256=`8ffe22bcc2785496a64f83c665a74745d922bbbe5f4ec28144824158548c262e`。已恢复原正式 loader、删除测试 selector 和已备份的霜冻临时探针；恢复普通 shell 后正在启动正式 archive 核查。设备 OfflineProfile SHA256=`b91e4c69153e6128053c4dfd2ff229002f769bbc10881f239c160884b4e8a27d`。
- 自动化经验：普通 `am start` 仅把既有 MainActivity task 提前时，不一定重新消费 automode extras；本轮通过已观察到的“启动游戏”按钮完成真正冷启动。后续自动化显式使用 `-f 0x20000000`（SINGLE_TOP）让 onNewIntent 接收新意图。安装的伴侣 APK 与磁盘构建 SHA256 相同，不归因于过期安装。
- 肉鸽、历史活动只读契约分别产出 `outputs/codex-rogue-contracts.md`、`outputs/codex-historical-activity-contracts.md`，不作为玩法已经实现的证据。账号资料/设置事务正由新 sol 高模式实现任务执行，等待提交及独立评审后才部署；印章与背包契约正在核对。
- 用户已明确选择：**保持原版要求，缺证据的分支暂挂，最后集中核对**。不可为肉鸽隐藏计分/失败惩罚、缺失225…随机掉落池、普通出售单价或其它未证服务端规则自行补成本地规则；其余有证据的模块继续执行，不能将暂挂分支或现有实验重建内容当成原版已完成。
- 账号事务候选 `6f7a60d703c751a35a946f1cdf67e36ae7e59d6c` 曾通过30项聚焦、194项全量，路由接入增至105/296；但独立评审发现3个 Important（首次同步包延迟覆盖后续库存、归档启动覆盖持久同步键、当前头像/过期框旁路），**尚未部署**，由原实现者补TDD交错回归并修复，再交原评审者重审。已消费序号会被原Net/MsgWaiter丢弃，不能把直接调用消费者的已消费重放称为正常网络路径；待修真实风险是首次/未消费的延迟投递。
- 正式 archive 恢复冷启 PID=8458，10:58:26设备内收到版本请求，进入主城并显示当天探索合约领取页，未点击领取。强停后原 actor/cardList/sceneInfos/chapters/teams/passedStages/battleResults/processed_battles/gachaInfo/gachaRecords/monthCardInfo 全部保留，无新增业务回执；正式loader字节一致、selector已不存在，ADB普通shell。快照 `build/codex-resume-20261208/archive-after-formal-boot.json`，revision=509；启动日界/会话等正常初始化与研究数据混入区分记录。

### 当前继续位置（账号原UI验收与印章评审）

- 账号3个Important经 `9b9f6bf0510cc340f6a35d218e05b752e2011203` 修正并独立复审Approved。原RenameWindow实测 `NameTxt.maxLength=8`，证据 `outputs/device-codex-actor-ui-probe.txt:2`；随后 `8f54dcd025d91b5b2ad274762b3f72af0ec0c95a` 补原UTF-8规则2–8字符及9字符零扣费回归，37项专项、**201项全量**通过，最终快审Approved。原服务器独立上限仍不声称已证。
- 设备运行的是不可变 `build/releases/8f54dcd025d9/` 包：26个loader/模块、437979字节，manifest逐文件SHA256已与设备核对。工作树后续提交不得直接混入这个验收。正式archive暂停保留在509，当前为 **actor-research**，账号UI副本只把首改次数设0、绑定钻石增加300作首免/后续收费对照；正式档未执行这些修改。
- 当前设备主加载器 `o` 来自 `build/codex-resume-20261208/actor-acceptance.lua`，基础loader为 `o.actor-base.lua`（不可变8f54dcd），报告 `offline_actor_acceptance.txt` 已设为普通shell可读。诊断命令文件 `offline_actor_command.lua` 只在这个带testFixture的隔离档每0.3秒读取一次，执行返回的 `function(result,util)` 后删除；用于只读原UI和回执探针，最终必须移除。原账号模块在Bootstrap为私有local，没有 `result.actor`；一次诊断错误引用该字段中断启动，已改为同store/session工厂实例，失败探针和Unity日志保留，没有据此修改生产API或原包。
- 原词库将LocalOne/TestOne/TestTwo判为敏感，客户端未发改名请求；保留词库原逻辑，查询确认RiverSky/CloudSky等可用。真实原UI首改 **RiverSky**，session=86/sequence=82/revision=522，次数0→1、钻石440不变；第二次原UI改为 **CloudSky**，sequence=89/revision=523，次数1→2、钻石440→140。第二次前由隔离探针先排队原 `ActorService.SyncItemsReq`，再让真实UI的ChangeName走正常dispatcher，最终原缓存名字/余额/同步键断言一致，未被延迟同步回拨。两笔直接重放原回执均不写档不重复扣费。证据 `outputs/offline-actor-device-report.txt` 与 `device-codex-actor-first-free-complete.png`、`device-codex-actor-paid-rename-complete.png`。
- 原UI生日默认1月1日，经原二次确认发出 `SetBirthdayReq`（session86/sequence119/revision525），直接重放幂等；原资料页显示1月1日、设置按钮消失。刚截图位于弹窗关闭动画，下一次保存稳定截图。下一步继续物资可见、展示卡、头像、时装展示、设置，然后冷启动及旧回执恢复，最后恢复正式档和清理全部本轮探针。当前app PID=30220，ADB仍普通shell。
- 霜冻索引修复 `e154a348fc0a9512a2d60a06797e8e392ade8cdd`（仅Battle/Frost测试）已过8专项、201全量和独立评审Approved；只对有stageInfo证据的场景8清理数字/字符串通用passedStages污染，主线/爬塔及独立霜冻字段保留。尚未在设备部署此提交的迁移，后续需用已领奖frost-research冷启核对。
- 印章已证规则候选 `dffdb5b08ebe806a9902345a1923b511bff0307a`，206项全量通过，11个所属源码/测试文件，报告 `outputs/codex-seals-evidenced-report.md`、差异 `outputs/codex-seals-evidenced-review.diff`。独立评审进行中，已发现明确不同ItemInfo.uin仍可穿戴/扣料/叠堆的Important，等待完整评审后由原实现者修复；未部署。
- 新台账候选为296请求、111接入、107沿用原implemented_local分类、4 partial、185未接入；路由数不能当全系统完成。印章概率<100%合成、最后已穿戴原料消耗、0首次非零成长仍按用户要求暂挂。源码新HEAD与设备8f54dcd版本明确区分；后续有依据的模块继续推进。

### 账号冷启动与霜冻索引迁移的新凭证

- 印章三项Important已由9332ac6修复，31专项与209全量通过，独立复审规格通过、质量Approved。显式外来64位uin不能穿戴/扣料/叠堆，SealMgr只在构造请求时读副本且发Net前及异常时恢复，三种成长共用上一品质下限。未证分支原等待标志需关窗复位、长按可先播放原预览动效，仍列Minor待实机核对；没有伪造成功回调。
- actor-research原UI新增：生日101；展示三成员10000117/10000143/10000104（seq158/159/160），第4名被原UI上限拒绝；已拥有头像12001401（seq173）；公告提示1→0（SaveSettingsReq seq239/rev531）；主页展示增加已拥有时装，列表12001181/12001171（seq282/rev532）。所有九笔写操作各自原会话重放不改档。月卡浮层由原UI领取本日150欧泊和2体力药，研究档欧泊140→290，正式档无该领取。
- 不可变8f54dcd设备冷启动新PID34910，12:00:58本机桥接收到版本GET；账号报告status=OK、oldSession86/newSession87/rev538，九笔旧回执重放完全相等且不写档，原ActorData名字/生日/头像/展示时装/余额与存档一致，公告设置0保留。证据outputs/offline-actor-cold-report.txt、device-codex-actor-cold-profile.png、device-codex-actor-cold-bridge.txt；原UI完成与冷启快照分别actor-after-ui.json/actor-after-cold.json。
- 正式archive在账号研究全程与archive-after-formal-boot.json逐字节一致（rev509）。原物资可见开关实际资源中不可见且不可触摸，仅保留协议回归证据；ChangeFace旧入口、FinishGuide新号流程及完整设置面不据此宣布实机全覆盖。误点进入的每日任务页未领取奖励，device-codex-actor-cold-settings.png实际是任务页，不作为设置UI凭证。
- 已部署独立复审9332ac6不可变包27文件454176字节，逐文件SHA与设备一致；不是工作树中的背包候选。当前槽frost-research，新PID37889、普通shell冷启。原霜冻索引迁移报告status=OK/frostGenericIndexAbsent=true，仍6088分/57层/4已领奖，四旧领奖和battleSeq7重放不写档（rev535），原奖励页仍4/4。证据outputs/offline-frost-index-report.txt、device-codex-frost-index-cold.png。研究前设备公告设置1已通过原PlayerPrefsUtil在该隔离槽恢复（报告actorSettingRestored=1）。
- 背包候选由主代理继续实施：十组缺处理器RED后，已证货币兑换/普通自选/职业组自选/体力药/探索批量事务通过聚焦；额外RED复现外来体力堆被错误加奖，已隔离归属并保留无关零堆。尚未提交/独立评审/部署，不能当实机已可用。覆盖候选114接入=108旧口径implemented_local+5partial+1有据禁用，182未接入；出售无原单价、未知225池、实体奖励及券权益暂挂。

- 背包提交884a18b经独立评审发现3 Important：奖励ItemTuple.int32溢出、等值浮点/整数幂等键分裂及sequence误用int32、原库存消费者测试不足；修复ae95c8b已通过34聚焦/223全量(63.97s)，独立复审规格通过、质量Approved。限期奖品生成缺证改为暂挂，当前确定礼包普通奖项实扫0个limitTime引用。设备仍9332ac6，背包尚未实机部署。
- 印章原UI：WearSealReq session85 seq55/76/85/119，TakeoffSealReq seq112，逐笔直接重放不改档；多孔、替换和单卸已验证另一孔保留，穿卸库存不变，原SealData及CardData属性与Battle字段一致。研究夹具在原账号既有解锁镜像中开放10213/10214，仅用于已有非零成长记录，不代表首次0成长已完成。原合成按钮尚未响应，正在查看真实日志/控件层级，不能把穿戴成功算合成或成长已验收。
- 后续主线章节奖励按新简报分派，场景1章奖配置有据；普通掉落/扫荡220…分配表仍缺证，历史副本其它域不被本任务替代。根STATE和所有当前未跟踪任务简报尚未提交；设备探针/槽位最终需清理并恢复正式档。

- 原合成按钮排查已定位为原UI层级：穿戴浮层WearRegion opaque=true、sortingOrder10覆盖右侧全高，Synthesis按钮sort0位于其下；返回栏opaque=false非问题。点击中央1000,800按原PopupClose流程令c1=0后再点入口，未改生产UI或绕过原事件。timeScale1、目标60FPS，未见原Lua初始化异常。

- 原UI确定合成成功：session85/seq157/rev522，21171101由6→4，21171102由0→1，金币768385→767385，原结果页总计1次/成功1次。90%无幸运分支经原二次确认明确暂挂，探针before/after完全一致无回执；原返回关窗已成功复位wait=false，材料/金币保持。幸运保成与大印章成长继续实机中。

- 幸运保成原UI成功：session85/seq179/rev523，21171104由2→0、21171105由0→1、21000023由1→0，金币767385→766385；原结果页1次/成功1次。说明原暂挂拒绝后关窗重开可复位并正常完成保成路径。大印章已有1级夹具首步原UI1→2（seq190/rev524）扣金币500与21000501×500，原SealData与Battle输入一致，0首次成长仍未开放。
- 章节候选f82a4ff，49聚焦/236全量(70.89s)通过，115/296路由、6partial；独立规格+质量评审进行中，未部署。共享库存仅最小导出纯函数，不把identity pb主机测试当实机完成。

- 长按后持久记录与SealData均15级，但原UI仍6级、左属性也停旧值（probe stored15/cache15/ui6，frames123904、focused=true）。为排除诊断时序，已从Net.Send恢复真正OfflineBootstrap函数，移除即时重放及请求录制两层（removedProbeLayers2），仅保留研究档只读命令轮询。原收起重开面板可显示15级，随后原打磨按钮正常完成15/0→15/1，品质青铜、上限30、左属性63/45/1435。下一步在不含发送探针的路径做15→30长按对照；在确认真实产品问题前不修改生产UI。
- 章奖修复4d8bb43已独立规格通过/Approved，无剩余分级发现。37聚焦、238全量(75.74s)来自实现报告。⚠通用RPC在战斗handler前仍同步体力时间，模块级非法战斗零写不能扩称整个RPC零写；须纳入后续事务时钟总体验收。原生pb/章奖窗口仍待设备。
- 原版规则核对报告codex-implemented-rule-boundaries.md：徽章副属性随机节点固定取首项与原文案冲突；常驻第61抽权重增量同时抬分母致6.67%而非公示7%；24000005四星18人均分忽略UP标记应有的50%条件份额。公示有据部分需校准，未知单卡/低星补偿分配与交叠保底最后集中核对。徽章证据边界任务已启动；实验远征不算原版完成，资源本常规掉落缺组表不能用空掉落冒充收益。

- 已排除发送探针时序：恢复BareProductionNet之后，原打磨15/0→15/1成功，原成功弹窗和上限30均可见；再长按12秒，stableGrowthProbe stored26/cache26/ui15，frames156302、focused=true，仍复现长按最终显示落后。UI时序只读分析任务进行中，未改生产窗口/动画。当前已强停原游戏并短暂root备份seals-after-ui，随后会恢复普通shell做持久回执冷启；正式archive仍需最终恢复。

- 印章不可变9332ac6普通shell冷启PID45826，研究档旧session85→新86；32笔原UI业务回执在新Profile实例重放，status=OK、receiptMatches/profileUnchanged/businessFieldsUnchanged均true，rev554，level26/quality1、金币698415、21000501余额182030。outputs/offline-seals-cold-report.txt与device-codex-seals-cold.png记录；冷启比较actor/items/cardList/sceneInfos/chapters/teams/wearInfos/battleResults/processed_battles，未重复发奖扣料。
- 冷启后原长按26→30，真机只读原生探针返回cache30/ui30/bar100、luaHandle=true、nativeProgress=false/nativeAny=false、transition=false、wait=false，原transition时长0.3000000119秒。此次界面恰显示30，但确认Lua句柄悬空；不与前两轮15/6、26/15的显示滞后混为同一次采样。保留原动画的收敛适配待实施，尚未修复或声称长按UI验收通过。
- 徽章证据边界候选6be876c：34聚焦与247全量(62.24s)，随机副属性节点及结果依赖恰等经验门槛的整笔请求暂挂，已交独立规格/质量复审。台账115路由=107旧口径完整+7partial+1有据禁用，181未路由；非完整游戏完成。设备仍9332ac6，不含该徽章候选、背包及章奖代码。
- 徽章6be876c独立复审规格符合、质量Approved，无Critical/Important。Minor为混合材料确定成长成功用例缺第二堆UID11的具体扣量断言，保留至最终分支复审。设备还需确认原Net通用错误与具体暂挂原因的同帧可见时序，不能以主机lastText替身宣称原UI已验收。已准备印章UI收敛任务简报，沿用原窗口渲染器和动画，下一实现基线6be876c。
- 印章UI候选07c60da：40聚焦/261全量(69.92s)，原竞态主机由cache15/UI6变为15/15、无悬空动画。独立复审另构造两个不同且尚未消费waiter：关闭重开后新4→5先回应，再投递旧3→4，原Service覆盖缓存导致stored5/cache4/UI4。Important已交原实现者增加生产投递回归及修复，尚未Approved、未部署。
- 已固定6be876c不可变包29文件473023字节，设备逐文件SHA一致，bag-research研究档从正式509副本只增加明确标记的礼包/探索兑换原料，不改角色/进度；普通shell新PID48870。当前实际原UI四笔UseItemReq(session85)为seq75/rev516：源晶134→132、欧泊140→380；seq82/rev517：21090502×2→0、所选21100001由15→17；seq89/rev518：21090102×1→0、第三组21173105/21173205/21173305各+1；seq94/rev519：有效期内莹草21110003×1、体力419→449。原Net原生pb/ActorData消费正常，每笔随后直接重放持久回执不写档。体力药不是21000201（该ID为闪烁星辉），后续记录以真实BaseItem为准。
- 背包验收探针曾误调用只有decode的OfflineJson.encode，原确认在发送前抛错、没有业务事务。已将探针编码接到原Json.encode，保留原错误日志并重走真实UI取得上述凭证；未据此修改生产业务。启动探索合约浮层没有产生研究档150欧泊领取（原余额仍140，随后仅兑换→380），不把一次点击意图记为已领取。正式archive已再备份到archive-after-seals.json，仍与archive-after-formal-boot.json逐字节一致，SHA256 ca6732f112f96d6549689a712c59fb7f69083ef75934736dd74c388d7b821110。
- 印章UI复审修复474177c已独立规格符合/质量Approved，无剩余Critical/Important/Minor；41聚焦、262全量(73.17s)。投递前只读投影六类原印章DTO，旧不同未消费sequence不能把已提交5回退到4，原事务回执保持4/5；原APK/XLua适配仍待设备部署。review报告与差异包已保存，SDD台账完成代码关卡。
- bag-research新增原UIBatchUseItemsReq seq110/rev520，真实多选21000311×2/21000312×3/21000313×1置换，碎玉55→60、晶玉45→46；即时直接重放零写。普通刻印石匣原UseItemReq seq117明确暂挂、整份profile/revision不变，实际Popup文字可读为“原版随机掉落池225…缺少分配表与抽样证据，暂挂待集中核对”，组件visible/alpha均true/1。截图device-codex-bag-random-deferred.png为原提示动画采样，长文字有裁切，不声称整句稳定排版已验收。
- 主线原PlotRewardWindow以继承cursor currentChapter50000104/currentStage50110401/rewarded50000102判第三章50110310已通，未补造通关。原领奖FetchSceneChapterRewardReq seq137/rev521入500欧泊、20000金币、10000映像符石；原缓存奖励游标到50000103，下一章50000104仍锁定，当前进度不变。余额880欧泊/788385金币/203340映像符石/449体力，原回执直接重放不再发奖。六笔业务成功及一个暂挂已保存outputs/offline-bag-device-report.txt与bag-ui-requests.json。
- 徽章原UI已选择真实既有四星21080241的0级记录并预览一颗上品磨石600经验、600金币、主属性54→72。确认时诊断记录器用原Json对稀疏数字UID映射编码，尝试按最大UID展开数组，阻塞在真实发送之前；已立即强停。实际备份bag-before-first-cold.json revision521，23徽章与研究初始逐项相等、上品磨石仍48，未产生徽章业务回执。已改捕获副本将映射键字符串化，原业务msg不改。保留500833字节旧稀疏记录为bag-ui-requests-sparse-original.json；恢复7条真实记录（6成功）为767字节紧凑对象，旧Batch映射2/3/1完整保留。正式archive-during-bag.json仍与正式509字节相同。
- 当前正用不可变6be876c、修正后的研究包装器进行bag-research第一次冷启：基础研究包装o.bag-acceptance.lua、主o为bag-first-cold-acceptance.lua，expected槽bag-cold-expected及offline_bag_replay_requests.json只用于读取比较。冷启将比较10个业务字段并重放6笔session85旧回执；结果尚待读取。ADB已明确恢复uid2000。新命令入口offline_bag_command.lua，旧seals/actor诊断文件不活动但最终仍须清理。
- 角色初态补证codex-card-initial-state-evidence.md：两份成功原服GetAllCardsRsp中18张level1/quality0/grade0的19项下发属性与原配置复算逐项相等，战力18/18相等；现有离线Gacha构造43键不能直接当原载荷。首次自选领卡/多份及部分周边效果样本缺证，继续暂挂。下一实施仅已拥有角色的单份自选转换，使用原ItemTipsWindow两个独立满额阈值，不顺带改抽卡；任务owned-card-choice-reward基线474177c已分派。
- 第一次背包冷启PID53102、新session86/rev527，6笔旧session85成功回执重放全部一致、无写档，10项业务字段均保留；outputs/offline-bag-cold-report.txt。随后原徽章LevelupBadgeReq session86/seq55/rev528成功：真实既有21080241、UID439976248513440893，0/0→1/90、主属性54→72、金币788385→787785、上品磨石48→47。原等级提升弹窗可见。下一随机强化seq64明确拒绝、整份profile/revision不变，原文案与原预览“随机提升1条属性”对应；原清空后同级经验seq67/rev529成功：1/90→1/190，金币787785→787685、普通磨石335→334。原ActorData与持久徽章完全相同；极品磨石仍15。后续seq86相同随机分支也零写，用来量提示框。
- 已拥有角色单份自选实现b68ed3a：56聚焦/273全量(70.51s)，独立规格通过/质量Approved；Minor为卡用例复用徽章测试磁盘夹具的耦合（offline_bootstrap_test.lua:714），保留最终复审。仅原select_type2已拥有单份的两独立阈值及转换，首次/多份仍挂；原服精确DropTuple.uid仍保留推导边界。
- b68ed3a不可变包30文件487626字节与设备SHA完全一致。普通shell新PID56274，13:50:51设备内版本GET；旧session85/86的8笔成功事务在新87/rev535全部重放相同、无写档，10项业务字段保留、徽章1/190不变。outputs/offline-bag-upgrade-cold-report.txt、device-codex-bag-upgrade-cold.png与device-codex-bag-upgrade-bridge.txt。正式archive-after-bag-ui.json仍与正式509逐字节一致。
- 新版原UI实际消耗原档已有探险者邀请函21090001/UID100011（没有追加该函）：在“已拥有”列表选烈风，经原重复转换二次确认，UseItemReq session87/seq63/rev536成功，真实DropTuple为10000109、isNew=false、既有cardUid495645239000736832。卡仍47张，邀请函消失，烈风信物21070109×1/UID100027入账，璀璨星辉21000202+3（24→27）。原立绘页明确显示“重复获得 烈风的信物+1”“重复获得 璀璨星辉+3”，并非新增卡；即时原回执重放不重复扣/发，原缓存/库存数量一致。截图device-codex-owned-card-convert-stable.png、只读验证在offline-bag-device-report.txt；这第9笔尚待再冷启，新数据仍仅bag-research。
- 暂挂提示实机稳定帧测量WordTxt665×31、遮罩父448×44、alpha1，确有裁切。文案任务e439270缩19处，92聚焦/273全量(68.76s)；独立复审要求补回抽选与初始等级、实体重复转换两项细节，6986cf6已修正、52指定聚焦(4.48s)、最终规格符合/Approved，无分级问题。上次全量273对应e439270，未把纯文字续改52聚焦说成新全量。所有展开最长18字符；需新版原框复量，当前设备仍b68ed3a。
- 当前设备槽bag-research、普通ADB，o为bag-upgrade-cold-acceptance.lua，基础o.bag-acceptance.lua的只读命令入口offline_bag_command.lua。当前磁盘源码6986cf6（尚未部署），源差异与报告齐；根STATE/简报/缺证台账/SDD进度将单独归档提交。下步：备份并冷启第9笔角色转换；部署短提示验宽；新独立seals-ui-research槽用既有非零成长夹具实测已Approved的原长按适配，避免覆写已到30级的seals-research历史。最终须恢复archive/正式loader并清理已备份诊断文件，完整游戏各阶段仍未完成。

### 2026-12-08 第九笔背包冷启、印章原UI与存档性能（继续中）

- 不可变6986cf6共30文件487095字节已部署并逐文件SHA核对。bag-research第三次普通shell冷启PID59695，旧session85/86/87→88，九笔旧成功事务在revision542全部重放相同、无写档，十项业务字段与徽章1/190不变。outputs/offline-bag-final-cold-report.txt与device-codex-bag-final-cold.png；bag-after-final-cold.json已保存。正式archive-after-bag-final.json仍与正式509逐字节一致。
- 6986cf6原提示框实际显示“随机掉落池缺分配表及抽样规则，暂挂”，WordTxt405×31、父448×44、alpha1，整句可见，原随机箱请求零写。device-codex-short-reason-visible.png保留。没有将19处每一处都称为原UI已逐条验收。
- 新建独立seals-ui-research，仅从旧研究初始副本标记UI夹具，job1已有big1/q0/add1；没有回滚已到30级的seals-research。运行时只镜像既有老玩家解锁10213/10214，不代表首次0成长已完成。当前设备PID62461、普通shell，o为seals-ui-acceptance.lua、基础o.codex-approved.lua；只读命令offline_seals_ui_command.lua、报告offline_seals_ui_report.txt。
- 6986原SealWindow实际确认_offlineSealUI=true且裸生产Net.Send。长按稳定采样store/cache/UI均10，续按均15，句柄/原生Tween/transition/wait/check全释放、左属性随原UI更新。首次过早帧出现cache/store不同步采样断言，保留COMMAND_ERROR，不能当稳定产品失败。原15级打磨q0→q1成功，原“打磨成功”弹窗可见，金币759855→709855、成长材料191470不变、上限30。
- job2初始0的首次长按先被原前端“强化材料不足”拦截，未到后端；原日志firstGrowthRejected命名不准确，已追加CORRECTION。随后仅研究夹具事务补21000502×2000，revision532，刷新原页后重试真正到后端并按“首次成长的开启条件和初值待核对”暂挂，整份profile字节及revision不变。提示WordTxt428×31、父448×44，预览收回、等待/句柄全释放。切回job1原按钮16级成功，金币709105、材料190720，证明暂挂后仍可继续有据成长。device-codex-seals-ui-real-first-growth-rejection.png与device-codex-seals-ui-post-reject-growth.png。
- 一次性时间探针只包SealBigLevelupReq，并在调用真实Send之前恢复裸函数；Unity realtime测单次同步处理1010.25ms、下帧delta1033.33ms，os.clock进程CPU1135.71ms不能称墙钟。Stopwatch.StartNew在该IL2CPP不可用，前次探针因此未安装任何包装。只读分析outputs/codex-profile-io-performance-analysis.md定位暖缓存仍每次读并解码主档及六次整档深复制，Windows基准不是Android分段计时。
- 通用战斗缺证掉落组边界5e404fe已独立规格通过/质量Approved，102聚焦与288全量(74.22s)。新Prepare及Challenge含未证220/221组时先拒绝再扣费/时钟；合法无组主线保留原首通奖。台账115路由=105旧口径完整+9partial+1禁用、181未路由，均不代表完整玩法完成。Minor：旧缓存重放在battleData校验前；原胜利监听另发GetSceneInfoReq可走其独立体力时钟，不能把单次Battle RPC零写扩称整条客户端链零写。
- 当前源码HEAD5e404fe，设备仍6986cf6，不含战斗新边界。存档提速任务profile_save_cost基线5e404fe由sol高模式执行：仍每次读主档并精确比对已验证文本，外部改变/坏档/恢复回退完整验证，不改格式或恢复保障；所有失败清可信文本，实际写盘失败按旧规则失效currentEnvelope，非法导入保持旧暖加载语义。候选未提交或评审部署。下一步继续印章长按至30/关窗重开/冷启与旧回执验证，独立评审存档候选后再同场景实机比较；最后恢复正式档和清理诊断，继续其余全部系统。
- 印章新版长按17→30原UI稳定store/cache/UI30，品质1，属性56/70/1120，所有句柄/transition/wait/check均false，金币696255、材料177870。原返回确实关闭SealWindow；其下原月卡浮层未领取，随后用原服务/窗口API重开并原生点大印章，仍30及相同属性。seals-ui-after-level30.json保存revision547、30笔原UI印章回执（29成长+1打磨），冷启动验证脚本已准备，尚未宣称冷启通过。
- 原ADB shell可读取研究档但正式archive权限不同；直接pull正式档失败后本地生成空目标，后续字节断言当然失败，不是正式档被改。强停后短暂adb root只读重新备份，确认archive-after-seals-ui.json与正式509完全相等、SHA仍ca6732…b821110；已立即unroot并id确认uid2000，再冷启。不得把失败空副本当档损证据。
- 存档候选f4f72b5通过65聚焦/288全量(85.52s)后，独立复审给Changes Requested：有限小数在French_France.1252数值locale下由原Json.encode写成非法ratio:1,5，暖实例会误信并覆盖最后好备份。原实现者已RED复现、补保守数值格式前置，正在重测；设备未部署该候选。
- 为公平安卓对照，另建seals-perf-baseline与后续candidate独立槽，使用相同749967B来源的标记夹具（已有1级，不证明首次开启），保留原seals-ui-research30级。当前设备6986cf6、slot=seals-perf-baseline、PID2014、普通ADB，o=seals-perf-acceptance.lua。三个原按钮单级1→2→3→4的Unity同步耗时1005.76/1093.19/1128.69ms，下帧1016.67/1116.67/1150.00ms，调用前均已恢复裸Send。最终store/cache/UI4、无残留句柄/等待；金币766835/材料198450，报告outputs/offline-seals-perf-baseline-report.txt与seals-perf-baseline-after.json。候选同输入对照待独立Approved后执行。
- 招募只读分析outputs/codex-gacha-original-boundary-analysis.md完成101池和15个四星UP核对；所有新出卡仍需组内权重/隐藏计数转移证据，不能仅校准已知边际率后继续未知抽样。下一独立实施简报2026-12-08-gacha-original-evidence-boundary-task.md已准备：暂挂新DoGacha，保旧回执及原概率/记录只读，覆盖外层体力时钟；尚未分派或改代码。
- 存档修复8e686366bed8ab08d5396f75d579e5b78b7474ee通过65聚焦(7.32s)/288标准(75.34s)。独立二审规格符合/质量Approved，无剩余分级问题：原法国数值locale反例现在1次读/1次旧档解码且保好备份，普通小数点仍1次读/0旧档解码。最终两对宿主总路径603/586→323/337ms（不是安卓数据）；完整报告与复审已落盘。已从该提交生成30文件489925B不可变包，准备部署。新招募暂挂任务可在此批准基线上继续；设备验收仍由根代理隔离执行。
- 已部署8e68636不可变30文件489925B并逐文件SHA核对。独立同输入SHA ea9f406d…5bb4d41的安卓原按钮1→4对照，基线1005.76/1093.19/1128.69ms，最终干净候选676.15/531.68/707.89ms，中位1093.19→676.15ms（下降38.15%）。十项业务字段完全相等、各三笔2/3/4级回执、两边revision519；仍有同步停顿，不称全游戏性能验收完。outputs/codex-profile-native-acceptance.md及offline-seals-perf-clean-report.txt保存。
- 首次候选试采在面板未展开前点空；诊断源码名子串检查误匹配自身字串，未消费的包装叠加导致首次真实成长四条计时。已精确匹配source==OfflineBootstrap，另建seals-perf-candidate-clean并目视确认按钮后重采，最终上述统计仅取干净三次。旧采样完整保留、不算额外业务，也未因此改生产逻辑。
- 8e68636普通shell冷启seals-ui-research PID10507，session85→86、revision553，30笔原UI旧印章回执全部原值重放，主档字节/版本及十项业务字段不变。原生重新打开面板store/cache/UI30、q1、属性56/70/1120、金币696255/材料177870，句柄与等待全false。outputs/offline-seals-ui-cold-report.txt、device-codex-seals-ui-cold-level30.png；该诊断新文件普通shell不可读，先由app只读转录到原可读日志，后root备份原文确认，未要求root运行冷启。
- 招募候选f8dcb2f通过81聚焦/307标准后独立Changes Requested：drops={{}}不完整历史回执被误判成功，原LotteryService读nil item崩溃，且晚损坏项可先发通知。修复9f39424整体检查消费者必需的真实卡元组，89聚焦/315标准(87.41s)，现交同一reviewer二审；仍未部署。台账115路由=104旧口径完整+10partial+1禁用、181未实现，不是全游戏完成。
- 已准备下一成员图鉴/关注/事迹实现简报2026-12-08-card-collection-task.md；readonly35锚点报告codex-card-handbook-contracts.md解释单步成长、0全激活、普通全领、focus与看板区别，以及storyEventsDirty/infosDirty迁移不齐。尚未分派实现。音乐两设置RPC另有只读取证，未实施。
- 当前额外实机导航：通过研究命令强开原FormationMgr金币本50130101/scene11，但原启动月卡浮层仍压住窗口；首次误用不存在CloseWindow全局已修为UIMgr原API，错误仅在诊断。原月卡请求session86/seq84确实只入账一次，revision554、欧泊140→290、莹草2→4；在此跨窗口研究导航序列中MonthGetWindow仍controller0，原关闭按钮handler也未立刻消失。保留截图/日志，不作为自然月卡UI验收，不据此改生产代码。准备通过不抢开任何窗口的冷启排除研究栈干扰，再验证真实编队开战拒绝。
- 强停后已保存seals-ui-after-resource-navigation.json、原cold日志及完整report，正式archive-after-profile-optimization.json仍与正式509逐字节同SHA ca6732…b821110。当前设备8e68636，槽仍seals-ui-research，主o换为battle-evidence-acceptance.lua（只在20秒后建立只读命令，无强开窗口）；入口offline_battle_evidence_command.lua/报告offline_battle_evidence_report.txt。ADB已unroot并uid2000后冷启。旧seals-ui-cold-acceptance不可直接再用其旧expected，因后来确有本日月卡入账；不能把差异误判为回执重放写档。最终正式档恢复与诊断清理仍待全部任务完成时执行。
- 上述不抢开窗口的自然冷启已稳定进入主城（device-codex-battle-natural-cold.png），session87、PID13588，余额290欧泊/134源晶/419体力；月卡不再弹出，领取标志冷启正确。不把此前研究跨窗浮层异常说成已确认生产故障，正常领取即时演出仍列自然流程复核。
- 原金币本编队50130101/scene11/1人队，原开始与人数确认后确实到Prepare，8e68636原生回包PrepareBattleRsp/-1000，提示“缺普通掉落组22030101分配表”实际331×31、父448×44、alpha1，完整可见。研究一次性guard在真实Send前恢复裸函数，RPC同步与投递后0.25s整档字节/表/版本560全部不变，体力与首通不消耗。再次原开始仍可弹人数确认，已取消，证明按钮释放。outputs/offline-battle-evidence-report.txt、device-codex-resource-drop-refused.png、device-codex-resource-button-released.png与原logcat已保存。
- 主线50110102正对照尚未实际发起：取消/返回后立即TryOpen被同名已开窗口拦截，ClickBattle实际stageConfig仍50130101，不以mainlineRequested日志当已切关。再次返回后InitBtn的uis扫描未得到非nil，之前没区分“没有找到upvalue”与“找到nil”，不能据此断言窗口已关闭。当前只读Runtime frame31961/timeScale1/unscaledDelta0.15、GRoot一层容器，仍待同帧检查真实UIMgr bridge/窗口ID/原ReturnBtn坐标。源码分析outputs/codex-formation-ui-closure-analysis.md已定位UIHelper同名窗口拦截及OnClose顺序，原窗口未改。下一探针从GetWindow/IsWindowOpen/contentPane ID与真正触摸目标比对，避免用点击特效或截图代替事件证据。
- 招募最终a9e0258ab5e8dca0db5e0d7da96922cdf7602342已独立规格符合/质量Approved，无剩余分级问题。先前几轮未批准候选中不完整掉落、转换与整体protobuf编码前401、无效展示池、稀疏掉落截断风险均已在部署前修复；35独立针对用例通过，最终96聚焦/322标准(104.18s)、基线diff --check通过。设备仍8e68636，招募未部署实机；接下来在批准基线上实施成员图鉴/关注/事迹，同时根部署固定招募包做原UI零扣费/释放/历史和概率页验收。
- 原编队同帧最终证据frame40969：IsWindowOpen/IsWindowInList均false，GetWindow=nil，栈顶HomeWindow，uis/stageConfig/contentPane等upvalue均found=true且nil，timeScale1；原返回实际完成关闭。此前快速再次TryOpen确在旧窗口未关时被拦；现已待确认关闭后重新打开，实际stage50110102/scene1/1人队核对通过，不据早帧截图判生产卡死。分析报告已追加此结论，未修改原窗口。
- 8e68636原主线正对照真正开战：原按钮/人数确认，Prepare原生pb45B，体力419→414、nextBattleSeq8，revision562。原客户端作战获胜，seq7、854帧、3杀、firstPass=false，实际Challenge原生pb8864B，revision563；立即同body直接handler重放回执原值、整档字节/版本不变。原数据页显示茉莉输出962、承伤121/治疗93，三敌262/350/350；解析原pb友方伤害亦962，不将未填totalDamage字段说成0。截图device-codex-main-control-result-data.png、原pb native-main-*.pb与offline-battle-evidence-report.txt保留。
- a9e0258不可变30文件458556B已部署逐SHA核对。普通shell冷启session87→88，旧seq7真实body重放statusOK，854帧/3杀/非首通保持，主档字节/revision569及14项对照字段不变。offline_battle_control_cold_report.txt与本地offline-battle-evidence-report.txt有证据。正式archive-after-main-control.json仍与正式509逐字节同SHA ca6732…b821110。
- 原APK直接按原键重放12笔已有本地招募回执（93个卡tuple）并用真实pb.encode/decode逐一核对cardId/64位UID/数量/重复转换，全部原值且整档零写，gachaState与冷启前相同。此证据是旧身份factory+原生codec，不称为原网络同序重发或新出卡成功。
- 研究命令有一次在主加载器第17行读到空chunk，未执行业务；后改先push固定pending再同目录mv为命令，避免轮询读半成品。工具build/codex-resume-20261208/send-device-probe.py只接收该研究目录Lua文件，今后用其原子投递。原错误日志保留。普通tap偶有未触发，实际按住记录按钮命中原NameTxt→原GButton→FunctionList，发出真实GetGachaRecordsReq；后用250ms短按可靠操作，不据点亮特效判事件成功。
- 当前a9原限定池实际单抽mode24001921、十抽24001922与常驻券单抽24001021、十抽24001022全部真正到DoGachaReq并-1000暂挂。每笔同步及投递后全档字节/版本不变，无出卡演出；短原因286×31、父448×44、alpha1。限定前只为通过原前端库存门槛，以独立codex-fixture:gacha-ui-sufficient-currency-v1给研究档+3000欧泊（290→3290/rev570，明确非原奖），正式档无该变动；常驻使用既有15券，四尝试后仍15/3290欧泊/134源晶。原招募记录页实际加载旧本地记录日期2026/12/07，原概率详情保留2%、61抽7%、70必出与UP50%公示。截图device-codex-gacha-*.png均保留；此前未发请求的点击截图不算通过。
- 当前设备槽seals-ui-research、固定a9、普通ADB，主o已恢复battle-evidence-acceptance.lua（无旧cold expected断言），只读命令/报告仍offline_battle_evidence_*。为比较三个招募RPC临时包装Net.Send，下一步结束观察需恢复真正OfflineBootstrap函数；不得把观察包装当裸生产。主线/招募最新研究档还待备份，正式档最终恢复与诊断清理仍待全计划验收。
- 成员模块候选0218535初审三Important：no-op旧seq在新状态后重放写档、A的迟到回复点亮复用B组件、同UID替换后旧图鉴renderer仍持未领旧行。修复af6b5138e607fe0097ead475ee7788189b47cd72，75聚焦/331标准(86.21s)，独立原三反例与三邻近场景通过，最终规格符合/Approved，无剩余分级问题；尚未部署。台账119/296路由=105local+13partial+1disabled，177未实现，不代表完整游戏。将新建card-collection-research做原UI，原图鉴有49星已用49，允许仅新研究副本调整旧进度制造可测余星并明确夹具，不改正式档或声称自然养成。
- 后续原远征缺证收口简报2026-12-08-expedition-original-evidence-boundary-task.md已准备，不能让旧主线拼章/30天实验继续冒充原默认远征。战报只读报告codex-battle-record-contracts.md指出seq7 battleData按协议与原包一致，但主线原无1905入口且不会加载其总攻录制，不能直接InitBattle称可复演；旧实验远征双波只发布一个UID/冷启地图配置另有缺口，仅作为历史研究资料，不当原远征证据。
- 历史小游戏契约codex-historical-minigame-contracts.md确定第2期丰盈仓廪客户端全量物理与计分、一次正分自然结束、日奖及固定任务。第三局/零分与即时退出/原服跨日仍缺证；已删除“自行采用05:00本地日界”建议，用户严格原版优先。音乐播放两设置契约已核实70首/69bank，但新增顺序等未证部分不得自创；后续按证据推进，其余全部系统仍在总目标内。

### 成员原UI验收与原远征批准（继续）

- 招募观察已结束，Net.Send恢复精确source==OfflineBootstrap；gachaState/gachaInfo/cards47与冷启前一致，只有明确研究fixture的+3000欧泊，四笔新抽尝试均零写。最新研究备份seals-ui-after-gacha-evidence.json revision570已保存，普通ADB shell。
- 已部署成员Approved af6b513不可变31文件476061字节并逐SHA验证；新槽card-collection-research从上述研究档复制，仅更新testFixture说明，未改角色、觉醒或图鉴。实际47卡grade合计52，图鉴24041004已花49，剩3星。之前49星的预设断言在任何种子写入前停止，finally已unroot；并非修改图鉴进度或正式档。当前自然冷启session89、READY、普通uid2000，进入原事迹→成员标签；观察起点revision576、11张未领手册奖、欧泊3290。四RPC研究观察可直接原键重放并录原pb，尚待实际按钮验收。
- 原远征e0c2af2独立规格符合/质量Approved，Critical0/Important0/Minor1仅实施报告战斗正对照措辞，根已明确为宿主无界面Lua与兼容层，未称原APK C#。110聚焦/340标准及最终11远征专项已有输出；review补原探索parser清掉旧实验事件且旧字段/版本保留。设备仍af6，不把源码批准称设备通过。
- 下一原历史小游戏简报2026-12-08-historical-mini2-task.md限定第2期原物理和有据结算/日奖/任务；满次、零分退出与原服跨日继续暂挂。完整全部历史活动与其它阶段仍未完成，不以此子任务代替整体。

### 成员原UI写入及冷启完成，远征原窗退出修正中

- af6原图鉴全部激活0实际-1000、revision576整档零写，提示476px超过父448px。根只改两条文案提交6345078b6158f973328ab0caf1d2894d8b7f9618，91项Bootstrap/coverage通过(17.10s)，独立规格/质量Approved；新版原Service受控重测提示381×31px、父448×44px，RPC整档零写。旧/新该提示按标点计20→16字符，不沿用误报的22。
- 原按钮逐点24041005/24041101/24041102，session89、seq123/130/137，rev577/578/579，原跨组动画及控件已用50/51/52星，加成最终22攻击/11防御/240生命。全部47卡的基础attributes/power/quality/grade/level/fashionId与起始副本完全相同；原浮光详情226/58/2226按原叠加算法核对只含一次图鉴加成。
- 原手册礼物按钮FetchHandBookReward seq142/rev580，11份各20欧泊，原奖窗11项、3290→3510，原卡册和存档47个领取位true。原关注编辑10000117真/10000143真/10000117假/0假清空/10000144真，seq168/169/174/177/178、rev581–585；原重开列表浮光第一，存档和缓存仅该卡关注，不改账号看板/物品。
- 原列表OnHide批报6张默认衣装seq196/rev586，NEW及缓存读标收敛且无嵌套数组；已读卡再点seq203零写。浮光故事85010001 seq212/rev587，重复seq215零写；芙蕾雅故事85010001 seq231/rev588、突破语音85041171 seq234/rev589、风闻85010002 seq243/rev590。实际点击原突破感悟1显示播放进度和字幕。误入徽章页的device-codex-card-wardrobe.png不当衣装验收，本档非默认拥有衣装已读，不声称新增衣装读标实机写入。
- 共18笔真实请求、14笔持久业务收据，每笔即时原键handler重放均等值且整档不变。card-after-ui.json保存rev590；Net.Send已去观察包装。固定6345078共31文件454190B（只部署加载模块，不含源LoginScriptList），逐SHA验证。普通shell/uid2000冷启PID27649，session89→90、rev595；14旧回执用新Profile实例重放及原APK真实pb编码核对，整档字节/rev不变，19业务字段与冷启前一致、expected另槽字节不变，账号/卡册/事迹缓存52星/47已领/仅浮光关注/故事语音正确。报告outputs/codex-card-collection-native-acceptance.md。正式archive-after-card-ui.json仍与受保护509逐字节相同SHA ca6732…b821110。
- 远征e0原生受控5类请求6次（Info58、Reward73、GetStagePrepare74、Prepare83、旧seq5首末Challenge84/85）均-1000，每包19B，主档全字节/rev595始终不变，旧nextInitData回执和收益完整保留、不再换波。原领奖原因333px、关卡波次262px，均父448px。最初探针漏ld(Battle)造成BattleService nil，补显式加载后后三笔真实到达，原日志保留，不当产品错误。
- 原远征窗口拒绝后实际返回按钮未绑定（只在成功InitWithData→UpdateInfo才初始化），原按返回后windowOpen/bridge=true、HomeOpen=false，原UI验收未通过。诊断原CloseWindow后1s确为ExpOpen/InList=false、HomeOpen/InList=true，原栈可恢复。生产修正需在真实派发/Waiter结束后关闭同一前台实例再提示，不造Info或硬开Home；原实现者已RED并准备最小修正，尚未提交部署。当前观察包装全部恢复，主o仍card-collection-634-acceptance，命令/日志offline_card_collection_*。
- 第2期小游戏074dcd0初版112聚焦/345标准，但独立发现P2同ID普通原Service可读写历史日奖、P3安装半回钩不恢复，未部署。d463bb4修后114聚焦/347标准(88.47s)，二审规格Approved但仍P3：undo自身持续异常会中断其它回滚，正由原实现者补窄修。远征实现暂只读等待，保持一次一名实现者；小游戏候选不与固定设备634混同。完整七阶段与全部历史活动/肉鸽/新号等仍待持续实施。

### 原历史小游戏固定设备包与后续有据偏好

- 小游戏持续undo故障由cce03e8仅两文件修复，82聚焦18.90s，未重称旧347全量为新全量；原评审者独立复现持续apply/undo故障、较早回钩还原及同进程恢复原局，最终规格/质量Approved，无遗留分级问题。
- 原远征空白窗修复3186bcde61e94534013e032e43b2369051564631，以cce为基线，仅Bootstrap及两测试。115聚焦、353全量89.97s，独立规格符合/质量Approved。条件性等待层反例经原设备校准：NetCheckOpen=true且pending1时GetTopWindow仍StoryWindow；移除后pending0且revision不变。原C#不将NetCheck当主顶窗，按此校准后原并发/同序号重送通过；宿主旧替身误把NetCheck当Top记Minor待校准。
- 已部署固定3186bcd共33文件488668字节，全文件设备SHA核对；新槽historical-mini2-research从card-after-cold复制，仅改testFixture说明，无生成分数/奖励/曲目。正式archive-after-card-cold仍与正式509字节一致SHA ca6732…b821110，原成员研究槽保留。已unroot并uid2000后冷启，主o=historical-mini2-acceptance.lua，基础o.codex-approved.lua，命令/报告offline_historical_mini2_*。新小游戏尚待原设置入口/真实物理/领奖实玩，不以宿主绿测试算可玩通过。
- 音乐写操作续核codex-music-operation-evidence.md确认两类数组次序均用户可见，原归档均空；仅默认曲空列表初始化、首收藏/取消、保留至少一曲的删除具充分原意图，非空插入和移动继续暂挂。下一有据偏好任务简报已写，不自动发放70曲授权。

### 第2期原物理首失效帧与音乐候选（继续）

- 3186bcd在新hist槽普通shell冷启session91/rev600，受控原ExpeditionWindow实际native GetInfo seq67/-1000/19B；原派发后自动关闭，2s后ExpOpen/InList=false、原HomeOpen/Top=Home，提示262px/448px，整份profile字节/版本不变，无假Info。原菜单可正常打开。
- 原设置账号真实3条菜单+本地历史模式第4条，原丰盈仓廪主窗成功Info seq95/native280B，daily0/score0/records0且整档零写。实际场内原按钮左右移和长按放入，原UI积分66；原退出确认取消可续局，但10个物理体飞出，未结算、未发奖，不能把界面/宿主绿测试算原物理通过。45秒原录屏outputs/offline-mini2-native-round1.mp4约35.99MB，原首次异常晚于该录屏。之后按已明确暂挂退出分支返回主窗，零收获；重开第二诊断局18秒放入原积分213，也未结算。
- 单独原设备读数scale1.1994×StageScaleX.0111111、clamp(5.39,-9.66)~(12.41,-1.25)，正常20帧全部dt1/60，不足以排除更早微小帧。第二局逐帧只读包装捕获frame79568 dt=nativeDelta约10µs、timeScale1；前帧133.33ms、max速度.9965，坏帧max4157.9276。有效60帧JSON2363138B存build/codex-resume-20261208/mini2-first-physics-failure.json；最初ADB private pull权限拒绝生成空副本不当数据，改由app只读转录可读log后抽出有效JSON，未root运行进程。
- 原字节码按原opcode重编码/回转哈希一致，官方和stub14个物理TextAsset同字节。240个正常dt短局0逃逸；恢复设备两帧逐接触重放误差位置7.27e-13、速度3.58e-8、冲量1.08e-7，确认原接触纠偏depth/dt在10µs放大。守恒并入下一步四组无越界，普通步长原实参和原轨迹bitwise一致，详情codex-mini2-physics-diagnosis.md。新的技术修复简报mini2-time-step-task限定本历史World实例积攒亚毫秒步，未改原物理/随机/计分源码，连续小帧需另测，不创造服务端规则。Unity供出极短dt来源仍未知。当前原物理局用原UI暂停、world.step只读观察包装尚待移除，Net小游戏观察仍在；没有任何Play/领奖收据。
- 音乐879候选365标准后独立两P2：clean部分旧档丢归档授权，损坏偏好使编码中断不释放waiter，未部署。848986888a9e0b231a6325636ff8d134282e822c修后131聚焦24.43s/371标准100.43s，独立规格/质量Approved；原7定向+2邻近探针通过，无遗留分级问题。音乐原APK/真实音频仍待新隔离槽验收。
- 覆盖分类已按现场tools/rpc_coverage.py纠正：disabled_evidence三项实际是SaleItemReq及两项远征，**不包含**支付。原支付另见OfflinePurchase.CreatePayOrderReq明确拒绝及realPaymentDisabled元数据，原支付UI全面验收仍在最终计划。音乐当前126/296接入=103旧完整+20partial+3缺证，170未接，不能当完整系统通过。之前outputs远征报告中根误加的支付归类已修正。

### 音乐原UI与物理步长保护复审（继续）

- 音乐8489868在独立music-research原MusicWindow实际发GetStoryList seq55零写、默认曲70160002入播放列表seq56/rev606、收藏seq65/rev607、取消seq96/rev608、再次收藏seq117/rev609，四笔成功同键handler重放均原值且零写。取消回包实际2字节、原收藏标签列表0项，原星光页仍在；最后一曲的删除由原前端提示“音乐播放列表不可为空”，未发RPC且全档不变。展开原播放列表实际Up111/Down114均native-1000、全档零写，短原因“播放移动规则待核对”215×31px在父448×44px内；不补造非空插入或移动。
- 原FMOD实际curMusicSoundId1001、事件valid、getPlaybackState=PLAYING、音量1，timeline223236→225187ms，原页显示星光及收藏/播放列表缓存与档一致。这里只验已授权默认曲，未发70曲授权夹具。七笔真实请求及原body保存到研究导出，四成功记录；观察Net.Send/dispatcher已恢复。原普通UID2000强停冷启新PID45384，固定848源未改，20业务字段/四旧回执/原生pb冷启探针已投，仍待READY。
- 原物理步长保护c01f0e77ee0b93734bead3b8ffd04094bccae80b（父031f3f9）117聚焦、373标准101.12s/0 skipped，两个真实物理case均实际运行、14冻结模块opcode回转相同；独立规格符合/质量Approved，无Critical/Important。Minor为跨工作区冻结字节码和转换工具缺失时可能skip两例，最终验收需确认执行。不可变35文件499260B已生成含新增模块，尚未部署。Unity10µs成因仍未知，原APK自然结束、领奖、恢复仍待实机，不称小游戏可玩通过。
- 音乐固定848冷启session92→93/rev614通过：四笔旧成功回执原生pb往返和原结果相同、整档字节/rev不变，20业务字段及expected独立副本不变；原始JSON整份profile仅transactionSession不同。首次探针裸OfflineJson未还原@n数字键误报cardList，已只读定位并改用正式Profile读取器，原错误保留。原C# OpenWindow参数误用及随后窗口nil也仅诊断失败；实际点主城MusicBtn打开原页后，星光/收藏/播放列表均恢复，FMOD valid/PLAYING/volume1、timeline209711→211591ms，业务未写。证据codex-music-native-acceptance.md与offline-music-preferences-report.txt，缺证排序/其它曲授权继续暂挂。
- 已部署固定c01原物理保护35文件499260B，新增模块随包且每文件SHA核对。未覆写原historical-mini2-research，备份仍rev600且与mini2-before-music逐字节一致，无收获账本；music-after-cold已留存。正式archive-before-mini2-guard仍与保护509相同SHA ca6732…b821110。已unroot、UID2000冷启，READY c01/session92，主o=historical-mini2-c01-acceptance.lua，基础o.codex-approved.lua，仍用offline_historical_mini2命令/报告；实玩待继续。
- 下期原花田采撷契约已核对：70060501/70440001/70441001，原30秒和321动画、计数10/15/40，首自然正分局、深谷之花100日奖与70460101固定任务具依据；第二局、退出同形包与日界继续暂挂。真实归档同ID普通活动存在，故需三方来源隔离，不能按ID占用。下一独立实施简报2026-12-08-historical-mini1-task.md已准备，当前源码仍c01，未实施。
- c01原Mini2首局已实玩自然终止1237分，结算前rev605全程无收获账本。原Again seq90成功、原生整包8B/正文空，真实playSec0、counts空，rev606恰一条1237记录/一次收获/日奖可领，库存仍起始0麦穗/148磨石。即时同键handler回执相等/整档不变。原回调真实重开第二个不同world，pending初值0；读Info91显示daily1/score1237/record1。二局还在实玩，尚未领奖或冷启，不扩称完成。
- 现场首个只读Physics观察器误包新require实例；外置加载器对Offline模块每次load，不缓存，该探针实际未生效。只读确认原当前world marker=true且step source=OfflineHistoricalMini2Physics、pending0；改取实际historyUI闭包的physics实例后观察。正常原暂停1秒保持同world/输入计数3739/pending0不变，原取消后续局。第一局观测7874步累计136.4666585秒，raw=solver、差0，峰值30.4299、越界样本0；此段未出现<1ms原生步，不能写成已实测捕获微帧保护。45秒修复实玩视频20951987B已保存，探针/production值未改。
- 第一局原Again后第二world虽自然到858，但有两体逃逸，输入min1/60、micro0，未提交858。已保留现场并诊断原CloseToWindow回主窗，rev606/唯一1237成绩不变。原冻结求解器可在60Hz特定墙角和133ms扫掠两种控制下逃逸，尚无该局真实首跨前态，不能归因或擅改原碰撞。详codex-mini2-second-physics-diagnosis.md；此残余实机兼容性问题仍待查，不把局部保护通过当整体物理全部验收。
- 第三个world在原操作中抓到3次真实Unity约10µs：每次生产guard积攒/当帧solver0，次帧归并0.016676665673003秒，未速度炸裂。该局6929输入/6926求解、累计147.83335457021秒守恒、余量0/越界0，原自然788分。完整末150帧原始20972892B、SHA6d8336…667497保存在mini2-third-native-no-escape.raw.json（静态mass/inertia含原Json裸inf，原字节不改、另派生python-json）；明确非前一858首失效证据。
- 原Close提交788 seq156/rev607，账本恰1237+788两记录、总/日分2025、高分1237、收获2。原日奖162/rev608实际100麦穗，原任务70460201/UID7370547435420536577 seq170/rev609和70460202/…6578 seq174/rev610各300麦穗+10磨石，原奖窗及缓存均核；最终麦穗700、磨石168，其余库存和18业务字段与起点相同。五笔即时原键handler回放均原值/整档不变。原记录页倒序788/1237、无858，未达任务仍2/3等。
- 第三次收获启动原warn同步观察确为“已完成两次，后续规则待核对”，自动回原主窗、无新world/无RPC/全档字节与rev610不变。早先奖窗关闭后连续Back未命中仍在任务页，导致主窗/记录探针断言；同帧Top查清后单独原返回修正，原错误保留，不当产品故障。旧浮字几何采样漏过动画，未宣称该提示宽度实测通过。
- 五笔原请求和profile610已只读导出，所有world观测包装/原class/生产guard与Net.Send/dispatcher恢复；普通UID2000冷启固定c01进行5旧回执原生pb及21业务字段验证，尚待READY。独立Mini1候选e41ae00在111聚焦/382全量0skip之后复审发现两Important：结算OnInit延迟丢凭据、旧倒计时SetViewAsync就绪关闭新窗口；原实现者修复中，候选未部署。
- 固定c01普通冷启PID59482/session92→93/rev615通过：5旧成功回执原生codec及实际响应完全相同、当前profile全字节/revision与expected槽不变、21项持久业务字段/两成绩/日奖及首两任务已领恢复。原设置实点重进Main高分1237/日奖controller2，原记录页实点倒序788/1237，原ActorData700麦穗/168磨石。报告codex-mini2-native-acceptance.md；正常步未捕获首跨事件继续待查，不把此恢复验收当物理全部无缺陷。
- Mini1最终修复e1830f6a07043987526aaad81bf09fff26cb93f9（6526147实现），两原异步RED→GREEN，95聚焦39.65s/384标准131.50s，均0skip；同一独立reviewer二审规格符合/质量Approved、无分级发现。原每局用独立提交表及窗口身份保自然局来源。补充旧OnClose跨新同名窗演示依赖与已测原C#生命周期相反的宿主顺序，仅⚠，将在Mini1倒计时/结果窗实机核对该合约。不可变e183包已准备，下一新隔离Mini1槽不覆盖已完成Mini2或正式档。
- 原丰收市集18格契约已完成，只读原价/限量/原确认窗/10803及消费者全表覆盖有据，音乐/权益/无限计数等待核。下一历史市集简报2026-12-08-historical-market-task.md覆盖12候选有限永久物品及原UI事务，不以单笔金币代替整体，尚未派。
- 已部署固定e18339文件519952B并逐设备SHA核对；新槽historical-mini1-research仅复制原600研究副本、更新testFixture说明，不生成花/积分/奖品。已完成Mini2槽615留存、music-before-mini1与614副本逐字节相同、正式archive-before-mini1仍同保护509/SHA ca6732…b821110。运行前unroot/UID2000，新会话92/rev605；主o=historical-mini1-acceptance.lua，基础o.codex-approved.lua，原子命令新增mini1通道/offline_historical_mini1_*。
- 原账号设置保留3行和两历史行，实际滚动后点击“花田采撷”；Info55 native269B、零档。原321回调启动原游戏，实测原PauseBtn(313,55)，暂停elapsed16.250009031424不变；原按钮恢复后150次ADB原9格手势32.018s，47次实际成功采花，三类25/14/8，原积分780。原自然elapsed30.016674877534、原结果3花种及780与可信局完全一致，点结算前无Play RPC/历史账本、rev605不变。45秒19,554,086B视频包含暂停/后半局实际点击/自然结果，不宣称其拍全30秒原计时或录有音频。
- 原结束采撷Play84 native0B成功、rev606，只记一次780/三类数量/一次参与，原Info85 native409B刷新Main。日奖109/rev607 native24B真100深谷之花；首任务70460101/UID6937957417925110273 seq117/rev608 native73B真300深谷之花+10磨石。原奖窗、780/2000任务页、未达1/2、原记录1条25/14/8及780均实际核对；最终花代币400、磨石158、麦穗0，无Mini2历史账本。三笔原key直接handler重放均原值/整档零写，18其它业务字段及除两奖励堆外其它库存相同。
- e183原Countdown/Submit的Lua OnClose入口都已从native名称表移除，afterNativeClose再观测到Game/Main；没有观测旧OnClose迟到新同名窗，但这不足以普遍排除二审条件性宿主演示。首版帧观察器误遍历含watch函数的字典导致诊断回调异常，已停掉并改只看Countdown。后续启动快速点Close实际回设置而非原退出确认，截图不当取消退出验收；原Pause/恢复已有证，真正退出取消和native同名关闭合约仍待专门核对，不据假设改原规则。所有原窗口/Net观察器已恢复，当前已普通冷启e183验证3旧回执/21字段，尚待READY。
- 原市集任务已派唯一实现者historical_market，基线d977d8c；12有限候选均证为永久TupleType1物品，八个冻结原窗口场景通过，121聚焦66.61s/0skip，标准全量在跑。未评审/未部署，根设备仍固定e183，不混用工作树源码。
- e183原花田冷启PID21235/session92→93/rev613通过：3旧回执原生pb与实际响应相等、当前全档字节/rev不变、21业务字段和expected槽保留，400深谷之花/158磨石/0麦穗恢复。首轮冷启导航点入同ID普通ActivityDungeonWindow，相关Main/记录断言失败及图片已保留，不能算历史验收。此后同帧Top确认Home→ActorInfo，实际滚动并点历史花田，原Main780/780/2000/已领controller2与原记录一条780及25/14/8全部通过。正确图device-codex-mini1-cold-original-record.png，误导航另存…ordinary-stage-navigation.png；报告codex-mini1-native-acceptance.md。真正取消退出与条件性旧OnClose跨新窗时序仍未冒称通过。
- 市集db8cafc/报告12a2b15：121聚焦66.61s、392标准174.61s，0skip；初评唯一Important为普通10202旧成功回调关新历史确认，原实现者09aa9cb修、最终ce3cc62b98a629a40319c5b21c06a9bd8446375d。新共享窗代次保护从首次普通确认即可安装，仅隔离关窗动作，保留普通/回顾/回归原业务和来源callback；RED已重现、2回调GREEN、105指定组合53.27s/0skip，本次未重跑全量。固定增量包已生成，原reviewer二审待返，设备未部署候选。
- 竞技只读契约codex-arena-simulation-contracts.md已完成，原请求是ArenaOpponentFormation→GetStagePrepareInfo→PrepareBattle(scene5/对手rank/uin)→客户端先Challenge(win=false仅initData)取本地权威完整结果后原回放。冻结8核心的IsBattleServer原路径实跑一胜1271帧/一负1270帧，均4+4状态/8单位/4总攻记录，尚非APK。原文T390支持胜高位交换名次；原机器人组实体、赛季日界和部分经济缺证。可用50300101原四卡作为明确标记本地NPC练习模板，不冒充原机器人或真人；后续完整实施简报待核准。

- 市集最终28457fdeffdb2f126e7319474a2a9862981a7b51独立规格/质量Approved，奖页表述Minor已收准；不可变41文件542012B逐SHA部署。原UI使用小游戏实际700麦穗，seq59金币1/66褐晶石3/73金币1/91上品磨石1为4真实写621..624，最终430麦穗、706255金币、8褐晶石、50上品磨石、168普通材料，3格全次数保留/褐晶石售罄/四次原奖页实际可见。seq78头像框/83曲目/88无限金币均-1000整档零写，原因357/333/357px在448px原框内；失败后seq91仍正常。7条实际请求及4旧回执即时重放零写；19其他业务字段和其他物品堆不变。原Net/提示观察器已恢复。
- 市集普通shell新PID27848/session94→95/rev629冷核对通过：4旧回执原生codec与实际响应逐字段相等、22业务字段/当前整档字节/expected槽不变，库存和完整已购表恢复。mini1-during-market613/music614/formal509分别与保留档逐字节一致。原冷启动市集窗口恢复展示尚待最后实点，不能仅由READY或缓存称其已验收。
- 竞技隔离首ABI失败保留：outputs/game-code-134405是提取器插54的宿主规范化件，原Lua6.6报format mismatch；原库解析器实证此处要求00。改从官方bundle直接读未改m_Script，408B BaseArenaLevel与5664B BattleMgr原生私_ENV加载/语义均通过(2.58ms)，主全局/原窗口/全档不变。66物理raw闭包7,943,938B与来源/hash齐。不能把两模块ABI称原生整局求解完成。下一简报2026-12-08-arena-isolated-runtime-task.md，先原求解器，再完整原竞技事务/首播/回放。

- 市集冷启原UI最后实点已通过：实际Home→设置→滚动历史市集→原Activity2ShopWindow，再滚动见430麦穗、褐晶石售罄、金币剩98/上品磨石剩99，原标签及缓存相符，rev629不变。报告outputs/codex-historical-market-native-acceptance.md；条件性双响应奖页碰撞/普通旧确认跨新历史确认仍保留待校准，未增队列或冒称实际同时显示。原求解器Task1已交全新sol高实现者arena_isolated_runtime，根不改其生产文件；后续继续原竞技完整链而非以ABI作交付。

- 花田退出取消补测已实际通过：Approved28457fd独立mini1-ui-calibration605/session92，原确认文字与两按钮可见，elapsed15.416675747761暂停保持1秒；原Cancel后elapsed18.033342258463/paused=false，整档零写、0业务事务。第二次返回点晚落入自然0分结果30.000008212792，未提交；诊断CloseToWindow清理回Main、全档605/无账本，全部OnClose/Net/提示观察器恢复。真正确认退出、零分结算与条件性旧OnClose跨新同名仍未称通过。清理探针首次未递归定位uis断言保留，原桥包装来源已查清，不改生产。日志offline-mini1-calibration-report.txt及Mini1报告补章。
- 原竞技资产341个物理TextAsset/19,438,731B已预置设备arena-solver-research/native-assets/134405862109014364，全部设备SHA与官方来源导出相等；候选Lua未执行，等待最终提交与独立复审。设备当前仍Approved28457fd、mini1-ui-calibration、裸生产Net，准备稳定Home；市集629/Mini1613/音乐614/正式509已再次备份保护。世界BOSS契约codex-world-boss-contracts.md查明场景34原实时PVE、无限挑战/最高输出榜/每日前三次有原文；3002/1510原第6期关闭快照不能代替动态，未知日切/取消资格/并列/邮件继续集中核对。

- 花田后续原Yes已实际补齐安全暂挂：新观察基线606，实际Game0.099999994开始即发真实返回，原确认elapsed0.983333274暂停保持1秒；原Yes1300,620给310×31/448×44具体提示“退出结算待核对，未计入收获”，返回Main，0业务请求/无收获奖励账本/整档606零写，原观察器已恢复。上次605→606发生于离开Main的普通请求，不能扩大单分支零写。原退出结算及零分服务端规则仍未知，当前只验明确暂挂与可返回。
- 原竞技9b34514独立审查Needs fixes两项已正式交回同原实现者：P1冻结10000204召唤2081生成UID110009覆写右方单位，使胜1034/7327:2742变负2508/4242:7950仍complete；P2未知job999大印章被静默略过，原BaseSealJob仅1/2/4/5，旧正例job3无效。原算法和allocator不改，须在私域明确失败而非产错结果。最终修复/复审未返，未部署。

- 原求解器最终e608独立Approved，原APK普通shell两整局实际win1271/5055:2377、lose1270/2365:5055，66模块各43批、native各9747B、int64精确，主全局/package/profile606/原Home不变。额外六例实际通过：召唤高UID1034胜；110009碰撞第1帧failed无战果；job999第0帧failed；无碰撞110009仍可用；四职业0占位与有效成长正常。显式九空/非空全局后核OK。完整源码与组件四文件SHA固定，生产全局仍28457fd。报告codex-arena-solver-native-acceptance.md。
- 原生/宿主整包差异已归因并严格比对：原9747B/宿主辅助9721B差12空packed标签24B+空neutral2B；宿主编码前完整原表按冻结schema与native完整解码逐字段严格一致，4096种子/大整数精确。共72节点字段顺序差，未重写原包，二进制hash与对照报告/脚本齐。性能真实边界3.907s/两局，首init231ms/最大帧隙262ms；六例碰撞首帧173ms，不冒称每批<=10ms或无卡顿，后续原界面接线要核预热/加载时机。
- Task2计次边界收窄：原表5仅显示最大/购次补量与单次静态余5，当前1901/1503不返回fightNum，原操作记录消息分支直接return，不能推出胜/负扣1或初始额度。未采纳草案新五次本地配额；只在明确本地NPC对练模式跑原双方计算/真实战报，隐藏原次数/CD/排位资格，不计正式场次、不改榜位；原计次/排位/运营整体留待最后集中核对。正式任务简报arena-practice-chain-task.md已据此写，核心玩法不能替代完整竞技或完整游戏。
