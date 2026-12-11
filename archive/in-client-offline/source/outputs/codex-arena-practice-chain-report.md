# 荣耀之地本地 NPC 对练接线

从用户选择并确认的原布阵发起 1901。由原 BattleService 收到回包后自动发 1503，原 MsgWaiter 先登记，下一次原更新回调才开始隔离求解。完整战果经过原协议往返检查并持久化，再交原 BattleService 播放。原战报窗口的数据、时间轴和回放共用同一条记录，换装备与冷启不会重建历史战斗。

实施基线为 `b34ef5fb8d21b495cafb453566ba3bfb605a675d`，冻结原求解器证据为 `e608c337b335c7a2bfabae6f3fe11d72d90062ce`，生产和测试提交为 `5f9607342f26095c4215d3f5040ac5e4bda8c942`。实施期间根另提交只读调研文档。发布前仍需根独立复审和原 APK 实点。

## 入口与可复现对局

原旅程竞技页和日程入口显示「本地 NPC 对练」，大厅显示「本地 NPC 对练 · 不计场次、不参与排位」及「原计次与排位结算待核对」。大厅沿用三选一、刷新、布阵、防守、战绩和奖励说明入口。原榜入口陈列「本地 NPC 名单」，点头像走 1113 的原 PlayerWindow 只读人物资料。进攻布阵的对手卡走 1414。两者取自同一版本 NPC 卡组。奖励窗口保留原配置查看。

三个固定练习档的等级是 1、40、90。它们使用原 50300101 模板四卡、50301101 竞技地图和原 1001 总攻配置，名单排序和三个等级属于本地练习设置。原协议 rank 只用于定位三个候选格，实际原排位数据单独保存在旧快照中。

宿主对照在玩家左侧放置如下四卡，队长为 10000101，角色使用冻结默认时装、突破和觉醒 0。原站位职业校验接受这组输入。玩家各卡等级 40 选等级 1 时得到胜局，玩家各卡等级 1 选等级 40 时得到负局。原机隔离槽可用同一组有效自有卡蓝本，实际帧数仍取该槽的种子、养成和装备。

| 角色 ID | 玩家站位 | NPC 站位 |
| --- | ---: | ---: |
| 10000101 | 603 | 1203 |
| 10000134 | 505 | 1305 |
| 10000104 | 204 | 1604 |
| 10000118 | 102 | 1702 |

## 生命周期与存档

- 1902 和 1906 使用本地攻击槽 5。原防守类型 0 在两端各镜像一次，存协议右侧坐标。卡位、职业位、队长、总攻、已拥有建筑和玩家等级原费用上限在写入前核验。防守保存与攻击分开。原好友类型 1 和 PVE 通用槽 10000 走原有适配。
- `profile.localArena.attack` 和 `defense` 为玩家布阵。`pending` 绑定槽、事务会话、窗口、对手版本、确认、原请求序号和冻结初始阵容。1901 只预留共享战斗序号及保存本地攻击布阵。`records` 和 `recordOrder` 引用持久战报。`processed_transactions["arena:<slot>:<prepareSeqId>"]` 的回执只留记录引用及身份字段。
- 1503 不调用通用同步响应构建器。更新回调每批最多推进 32 次原更新或占用约 10 ms 的推进预算，技术批边界会继续等待。11 秒总看门限依据原 5/3/3 秒重发及之后的重连提示留出间隔，仍需原机长局校准。切换选择、原编队关闭、离开竞技或退出会话会取消待计算任务，释放各自等待项。旧条件不允许认领新版窗口。失效场次只保留可能已保存的合法布阵与无结果预约。
- 单次 `OfflineProfile.settle_once` 发布索引及一份十六进制 ASCII 载荷，保存长度和校验值。原播放内存取 native 解出的完整数据。1905 回放前恢复真实字节并检查索引、长度、校验和协议结构。记录 ID 与网络序号、结算序号分开，使用准确 int64，回执不复制战报。
- 已提交但消息丢失时从同一回执恢复。主档写前失败保留无结果的旧版本，主档复制完成后才报错则重读已有战报。已确定原首播消费的序号不会再次打开原战斗窗口。读取记录只读存档。文件写入继续使用现有临时文件与备份恢复机制。

## 宿主证据与原机口径

宿主使用冻结原模块的 Lua 5.4 回转件运行私域原 BattleMgr/BattleControl。在真实 OfflineProfile、原 Net、原 MsgWaiter、原 UpdateManager、ArenaService、FormationService、BattleService 和能在宿主运行的原窗口分支上串联。替身为宿主按冻结 schema 生成的二进制 protobuf、磁盘 I/O 适配、Unity/FairyGUI 对象与渲染入口。Android native protobuf、原真机触摸、窗口布局和播放渲染属于下一道独立门禁。

| 聚焦宿主对局 | 总帧 | 左伤害 / 右伤害 | 原战报载荷 | 初始化 | 单次原更新最大 | 验证与编码 | 存档写入 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 40 对 1，胜 | 1244 | 5055 / 2239 | 9803 B | 111 ms | 56 ms | 19 ms | 14 ms |
| 1 对 40，负 | 1332 | 2484 / 5055 | 9802 B | 100 ms | 50 ms | 18 ms | 12 ms |
| 40 对 1，左侧合法自有建筑，胜 | 1296 | 5055 / 2373 | 9887 B | 129 ms | 37 ms | 18 ms | 13 ms |

以上桌面样本来自同一轮宿主跟踪，使用该轮宿主时钟，不能等同 APK 帧间隔。Task 1 的真实 APK 初次初始化 231 ms，第二次 95 ms，UI 最大间隔 262 ms。当前接线将首次私域加载延迟到原有效更新，加载、首批更新、原 protobuf 往返和存档分别留测量点。Task 3 应在原机隔离槽区分冷暖加载、长局预算、短时阻塞和统计页响应，实际测量完成后再判断是否需要进一步预热。

应用私有目录的 `offline_trace.txt` 会记录 `arenaPrepare` 的建模和保存耗时、`arenaResult` 的求解与提交耗时，以及 `arenaUnavailable` 和 `arenaUIError`。真机需要从原旅程实点两场，核对原 1901/1503 顺序、首播和结束、两侧伤害及时间轴、合法攻防布阵、1414/1113 资料、冷启后战报回放和退出时各自等待项。随后比较原快照中的次数、排位与经济字段。

## 验证命令

基线失败用例使用原 10101/10112 和真存档，10101 已有快照，10112 返回未实现，原布阵没有打开。最初普通沙箱启动 Lua 遇到 WinError 623。使用同一命令受控重跑后记录上述业务失败。覆盖登记用例也先观察到 10101 被旧覆盖表判成完全接入。

聚焦命令得到 **125 passed，0 skipped**，用时 135.20 秒。新增测试覆盖真胜负、合法自有建筑、攻防坐标、NPC 投影、相同与不同网络序号重复、预约篡改、消息丢失、视图异步乱序、技术超时、取消、codec 失败、主写前后失败、损坏载荷，以及备战后和计算中的冷启恢复。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-chain-focused tests/test_offline_arena_lua.py tests/test_offline_arena_solver_lua.py tests/test_arena_runtime_assets.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_loader_lua.py tests/test_offline_battle_lua.py tests/test_rpc_coverage.py
```

标准命令得到 **421 passed，0 skipped**，用时 234.28 秒。另直接重跑 16 个宿主场景及三次新进程恢复，验证宿主窗口从原 `ArenaWindow.OnInit` 安装保护后，迟到的原加载回调既不能打开旧布阵，也不能覆盖原窗口的重开参数。暂存和工作树的 `git diff --check` 均通过。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-chain-full
```

## 原模块交付

原客户端从 `StarfallOffline/arena-assets/134405862109014364/` 读取原模块。使用固定原始 AssetBundle 和现有提取器生成本地交付树，目录里有 341 个未改写原模块，共 19,438,731 字节及 `provenance.json`。将该版本子目录和外置 Lua 一起装入隔离原 APK 的应用私有目录。

```powershell
python -B -m tools.arena_runtime_assets --snapshot resources/134405862109014364 --output build/pytest-arena-chain-native/arena-assets
```

宿主回转件额外适配了标准 Lua 5.4 的字节码头，仅用于测试。设备使用源包原样读取的字节。主 APK、原资源和被保护的设备档由根负责。

## 尚待原证据的规则

原机器人组阵实体与补位、真实匹配、正式排位换位提交、分区、赛季、日界、CD、挑战次数初值与扣减时点、购买与返还、原榜奖励和荣誉、资格、地图或建筑授权、任务邮件、原发起的防守来袭、回放保留期，以及原断线主动重入继续待核。T(390) 留为后续正式排位换位取证起点。档案中的原次数、名次和奖励字段保持原始来源，本地战绩仅记录这次模拟实际胜负。

## 2026-12-08 独立复审边界修复

施工基线为 `6983809d97aa77f13c3818575bd2356c65dd0c2c`。固定修复代码与测试为 `4eb7230c78ab2db98b919fcd807215dc3b2c187c`，直接父提交 `25da5a6124b81ff4d968909697428a8e30ed69af` 仅增加根的 DNS 与交接文档。初版 125 聚焦与 421 标准均保留在上文。初版宿主乱序通过覆盖的是原 `ld` 延迟开启布阵，独立复审继续发现原 `SetViewAsync` 自身缺少打开代际保护。 [独立复审](codex-arena-practice-chain-review.md) [修复简报](../docs/superpowers/plans/2026-12-08-arena-practice-chain-fixes.md)

### 基线反例

以下原复审脚本在固定基线退出 1，三项断言各有实际运行证据。旧大厅回调渲染了第 1 代组件，发送一次 10101，并拿到第 2 代上下文。悬空索引 `4640342402077294594` 使 10103 拒绝整表，遮蔽已列出的 `4640342402077294593`。已落盘重试在原布阵不可见时派发一次 101503，拒绝释放计数为 0。

```powershell
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' 'build/codex-arena-practice-review/boundaries.lua' '<WORKSPACE>/starfall-offline'
```

新永久用例使用 `tests/lua/offline_bootstrap_test.lua` 的 `arena-stale-view`、`arena-committed-hidden` 和 `arena-mixed-records`，各以独立档和同一批冻结宿主模块运行。修复前分别在「已关窗口写原 uis，期望渲染 0、实际 1」「离布阵的成功回包触发原监听，期望首播 0、实际 1」「10103 未交付任何列表」处退出 1。普通沙箱的 WinError 623 发生在启动 Lua 的边界，经同一脚本和参数受控重跑取得上述业务失败。混合列表的永久用例使用真实原计算战报及真 OfflineProfile，满足校验和和可回放载荷。原复审脚本中的合成好记录只用于基线复现。

### 三项闭环

- **原窗口异步初始化。** 大厅、战绩、排行和卡片详情在原 `OnInit` 处登记各自打开代际，原 `SetViewAsync` 完成回调在写 `uis`、渲染、启请求前核验归属。代理保留原桥接收者、`argTable`、参数与返回值，保留惰性加载。有效大厅仍发出 10101。宿主单列验证关闭后、关闭重开、两代相反就绪、子面板混投及离开大厅后没有可见旧窗的情况。复审要求的原 APK 同名旧 `OnClose` 与新开窗时序仍待实取。
- **1503 最终派发。** 正常结算、主档已复制后恢复、历史回执和不同网络序号重试进入同一个延迟派发门。最终核验持有当前槽和会话的预约、原选择与确认、同一打开实例及其原布阵参数、布阵可见性和对应未消费原 waiter。无效项逐个原样释放，其他 RPC 的等待保留。宿主实际原 `BattleService` 的 101503 首播监听在隐藏、关闭重开、替换布阵和会话失效反例中调用 0 次，合法写后恢复和丢包后首次恢复仍调用一次。落盘后失败或离窗保留原 1905 入口与原字节。
- **10103 隔离坏记录。** 每一索引逐项核对位置、精确 UID、槽、玩家、NPC、回执、校验和与原 codec 内容，按原有效顺序列出可读项。重复索引保留其原位置的第一次引用。坏项记录 `arenaRecordInvalid` 的索引位置、战报 UID 和原因。全坏历史走明确拒绝，真实空历史仍走原空列表。测试实算两场，注入缺项、稀疏及重复索引、错槽、错玩家、错 NPC、坏十六进制和校验和匹配但原快照身份错误的载荷。1905 拒绝损坏目标并释放对应 waiter，继续交付其余真实记录的原字节。相邻正常与冷启用例仍通过原数据页、时间轴与回放验证。混合读取前后存档文本一致。

### 修复后宿主验证

下列聚焦命令得到 **110 passed，0 skipped，45.72 秒**。范围涵盖 23 项竞技参数化用例及其三次新进程恢复、Bootstrap、真存档与 JSON、外置加载，以及相邻的原历史市集窗口。`-p` 指向构建目录内未提交的夹具覆盖，仅复用此前正式聚焦产物中的 91 个冻结竞技宿主回转件。逐件 SHA256 与初版标准套件同一原件一致，市集使用初版标准保留的九个原宿主回转件。修复后的全量标准、原 APK、native codec 性能和原机布局尚未执行。逐项校验使列表读取增加每条战报的解码和行编码检查，原机耗时随 Task 3 核实。

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-practice-fixes -p build.arena_practice_cached tests/test_offline_arena_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_loader_lua.py tests/test_offline_historical_market_lua.py
```

提交前运行 `git diff --check`，核对固定父提交和五个代码与测试文件的限定 diff。本节作为单独报告提交追加。

### Minor 台账

- 原防守 `level` 由正式匹配合同使用，冻结本地编辑器未设置。保持原本地缺省并将该字段随正式匹配暂挂，缺省 0 无已证匹配等级含义。
- Bootstrap 单入口标记可能让固定集合仍显示 `implemented_partial`，即使其中原域 handler 或专用 transport 路由发生遗漏。覆盖规则留待最终全分支核查，本轮以原请求运行证据逐项验收上述三处。
