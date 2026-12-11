# 原PvP隔离求解器原APK验收

固定组件e608c337b335c7a2bfabae6f3fe11d72d90062ce，独立规格与质量Approved，88聚焦/404标准，0skip。原APK运行Lua6.6，生产全局仍使用已审28457fd；组件从独立研究目录加载，不覆盖当前原战斗或提前接竞技RPC。当前选择mini1-ui-calibration，普通shell UID2000。官方341个物理TextAsset共19,438,731B、组件四源文件逐设备SHA核对相等；不使用宿主补54字节。

## 原APK两场完整计算

原Home稳定后采45个空闲帧，私域运行原BattleMgr/Control/Data/Scene/Unit等全闭包；由原IsBattleServer路径计算，未手设胜负，不装solver_control。每次Update驱动已审task.step，终态解绑观察器。

| 双方等级 | 原胜负 | 总帧 | 更新数 | 左/右伤害 | 原模块/批次 | native完整战报 |
|---|---|---:|---:|---|---|---:|
|40/1|胜|1271|1272|5055/2377|66/43|9747B|
|1/40|负|1270|1271|2365/5055|66/43|9747B|

两侧各4状态、8单位记录、4总攻事件，实际native pb编解码保留seqId9007199254741001/1002、账号UIN9007199254741001/1002及单位UID90071992547410011/10021，均为精确integer。未修改主BattleMgr/Data/Control/Scene/TableData/ProtoEnum等引用和package.loaded，原Home保留，完整profile字节与rev606未变、Net保持裸生产函数。

## 原修复边界与恢复

同控制器再由原字节运行六例，实际总7.7837s：

| 用例 | 原APK结果 |
|---|---|
|10000204召唤，高位UID|胜1034帧，伤害7327/2742，完整native战报9714B|
|仅将右首UID改110009|第1帧failed：arena unit uid collision:110009，无战果|
|大印章未知职业999|第0帧failed，无战果|
|同110009但原对局无重号|正常胜1271帧5055/2377，9717B；验证没有一刀切禁用该UID|
|原1/2/4/5全零占位|正常胜993帧7327/2980，9787B|
|四职业有效成长|正常胜816帧7327/2397，9672B|

失败后可继续下一场，没有错误结果发布、次数或物品写入。六例后原全局/缓存、整个profile606和Home不变；显式后核还比较九个原为空/非空的全局引用，状态OK。两次根诊断仅写研究证据文件，未发任何竞技业务RPC或更新主存档。

## 整包对照

原APK两份9747B与宿主辅助编码9721B差26B：12处空packed标签24B，加空neutral子消息2B；字段排列另有72个节点差异。保留两侧原始包，未改原编码。以冻结Proto.Schema比较宿主编码前完整求解表与native解码，两场全部字段严格相等，4096种子/int64不丢。详见[codex-arena-native-codec-compare.md](codex-arena-native-codec-compare.md)。不把两份原始bytes说成逐字节相同。

## 性能边界

同次采样两整局3.9072s。原初始化首/次231.201/94.971ms；原单更新最大20.996/24.170ms。空闲45帧最大间隔45.166ms，求解86帧最大262.451ms，runner单次最大232.178ms。因此10ms为让出预算，并非硬上限，当前不能声称无卡顿。全VM采样131697.7→峰170370.9KB、尾171871.8KB，包含主客户端且未强制GC，不能当任务独占峰值或泄漏结论。六例另见原摘要，重号例首帧含173ms耗时；后续原接线需处理初始化/配置和GC时机，不能改原战斗算法压耗时。

## 证据与未验部分

- 原摘要outputs/offline-arena-native-summary-e608.json；六例outputs/offline-arena-native-guards-e608.json。
- 原两包outputs/arena-native-e608-case1.complete.pb、case2；四合法边界包arena-native-e608-extra1/4/5/6.complete.pb。
- 完整原日志outputs/offline-mini1-calibration-report.txt（含ARENA_NATIVE_SOLVER、ARENA_NATIVE_GUARDS、POSTCHECK），稳定Home原图device-codex-arena-native-complete.png。
- 固定源文件manifest：build/codex-resume-20261208/arena-native-e608c337b335/manifest.json；实际设备路径files/arena-solver-research/e608c337b335与native-assets/134405862109014364。

本项只验原APK内隔离原计算依赖。原旅程/竞技/布阵→1901/1503→首播、结果、数据、时间轴和冷重启战报仍须后续原请求链实施与实点，不能称竞技已可完整游玩。原计次、排位、日界、赛季奖励及其它缺证分支按用户决定继续暂挂，完整七阶段尚未完成。
