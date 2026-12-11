# 原APK竞技原窗口流程所有权修复 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 修复原APK实证的大厅关闭/父窗隐藏被误判退出，使原NPC资料、布阵、首播与战报流在保留原窗口行为下成立。

**Architecture:** 对练流程所有权与单个窗口打开实例分开；原合法父子导航转交拥有关系，真正离开和旧回调仍失效。用原close/hide配置及实取C#标志顺序验证，不能改原窗口注册为hide或取消原关闭来迁就宿主假设。

**Tech Stack:** 既有OfflineArenaUI/Transport、原LuaWinRegister/UIHelper/Service/Formation/战报窗口、真Profile/原Waiter、固定原求解器和原Android复验。

## Global Constraints

- 原主简报和前次三项修复约束继续有效。用户缺证暂挂、本地NPC不计场次不参与排位、原伤害/帧/技能/回放/真实成长不改，不填假数、不注入scope、结果或空成功包。
- 4e611宿主复审Approved成立，但本轮原APK的1414/后续1901因scope丢失失败，不能称该版本实机完成。初版421标准/前次110聚焦的来源保持。
- 仅一个生产实现者。世界BOSS已冻结但其12个未提交文件仍在主工作树，禁止回滚/stash/收进本修复。根创建固定提交的独立Git工作树并给精确BASE/工作目录；你只在那里实施/测试/提交。主工作树只读，用于冻结资产/缓存和证据。
- 原APK/AB/注册配置/CA/hosts/代理不改，不操作ADB或设备。根负责STATE/SDD、主树合入、固定复审及原APK。原Native失败研究不作为成功金样。

## 调查依据

先读 `outputs/codex-arena-native-lifecycle-diagnosis.md`，实际完整日志在主工作树 `outputs/offline-arena-practice-report-before-lifecycle-fix.txt`。原 `LuaWinRegister.lua` 给Formation/Arena及其它竞技面板的close/hide关系；`UIHelper.OpenWindowWithFullArg` 按原配置交C#。实取的关键顺序如下：

1. 原174/175成功后，Formation原OnInit和显示已完成，再调用旧Arena.OnClose。当前ui.leave把仍在对练中的scope5清空，1414被拒。
2. NPC卡详情把Formation隐藏：open=false、hide=true、inList=true、GetWindow有原bridge。退出详情后同一Formation恢复显示。已关Arena仍在inList但无bridge；导航列表存在不代表活窗。
3. 原返回时，新Arena.OnInit/enter发生在旧Formation.OnClose/leave_formation之前。旧关闭不得清新flow/choice/formation绑定。尚未证实的其它同名旧关闭时序不编造成已测。

## 唯一修复任务

**Files:** 优先窄改 `patches/lua/OfflineArenaUI.lua`，确需时改 `OfflineArenaTransport.lua` 或最小共用UI helper/loader接线；新增/改动最少有意义的生命周期测试，必要原Bootstrap端到端场景；报告 `outputs/codex-arena-native-lifecycle-fix-report.md`。

### 必须满足的行为

- 用户从原大厅进入进攻/防守、榜单/NPC资料、战绩、奖励预览等本任务已承诺的原路径时，原注册要求关闭父窗就正常关闭，释放其原资源。对练流程通过明确的原导航/当前子窗身份继续，不把同一个Hall的OnClose等于整个flow结束。
- 允许有效隐藏父窗留在自己的子窗流程中。校验实际bridge/参数/代际与所有者，不能只看IsWindowOpen，也不能以IsWindowInList为永久资格。原NPC1414在原资料窗中、1113在正确NPC视图中可完成；普通人物、好友及PVE仍走原行为。
- 流程绑定必须由原已验证选择/原应答/原按钮导航产生。不能用任意同名窗、延时自动重入、每次请求ui.enter、恢复全局context或永不失效的scope绕过鉴权。离开到Home/旅程/其它非本地玩法、取消、过时响应及跨槽/会话仍清自身待办和等待。
- 保存旧闭包对应的打开实例/流程所有者，不按当前新context推断旧OnClose归属。原新Hall已创建后旧Formation关闭不能清它；前次3项Important（原SetViewAsync早期守卫、1503最终资格、坏索引隔离）不得回退。
- 原1503仍先登记Waiter、下一有效更新才求解，所有恢复/重送只一次提交和一次首播。区分原网络等待层、合法子窗隐藏与真正离开；不能取消一个仍属于原流程的合法请求，也不能让离开后的已提交回包重开BattleMgr。
- 真战报仍单份ASCII及稳定int64、1905可读、原数据/时间轴/回放同源。正常离场不删除落盘战报。原计次/排位运营继续明确暂挂且零写。
- 坏/过时资料请求不能留下误导性的成功空框，按其实际拥有的原窗代际安全结束/提示，不关闭后来新开的别窗。此项不能以伪数据填框。

### TDD和检查

- [ ] **先RED。** 回放原注册的close/hide和上面实取顺序：新Formation初始化后关闭Hall，随后原1414；详情隐藏/恢复父窗；新Hall初始化后旧Formation关闭。基线要出现scope丢失/1414拒绝等真实失败。测试需将原LuaWinRegister配置或其明确路径用作oracle，不能继续用“打开每个子窗永不关父窗”的假UIManager。
- [ ] **GREEN。** 按最小所有权设计修复，并验证全部本轮已承诺父子路径、原close/hide有效实例和真正退出。别为适配单个断言另造泛用窗口框架；需要跨方法/loader改动时写清实际依据。
- [ ] **必要回归。** 真Profile/原Net/原Waiter/原Service，原胜负和已提交重试、延迟回调、隐藏及关闭差异、关闭重开同/异窗、NPC详情、战报/回放与多槽/冷启。复用已有原冻结回转缓存，逐SHA证明来源；不可skip关键原分支后称全绿。
- [ ] **独立树资源。** 忽略的官方resources、outputs/game-source和game-code、tools/vendor只读复用主树；根或你建立精确目录链接/显式缓存路径，测试输出全在独立树build，不能写源资源或主树半成品。不要递归删带目录链接的工作树/资产路径。
- [ ] **聚焦及一次标准。** 按实际修改跑arena/bootstrap/profile/json/loader及具体相邻UI。生命周期鉴权和宿主窗口模型有实际改动后，在独立树跑一次 `python -B -m pytest -q --tb=short --basetemp=build/pytest-arena-native-lifecycle-full`，准确计数/skip/time。若有环境缺件，补路径复用而不把缺件当业务RED。
- [ ] **固定提交。** 自审及diff --check，只显式提交任务文件和新报告（可追加主竞技报告的当前指针，但不改旧实证）。给精确BASE/HEAD、根因、所有权/桥语义、RED/GREEN命令输出、原操作保持及native待验。别改主树/STATE/SDD/其它域或私档。
- [ ] **原reviewer复查。** 根给唯一固定包回原reviewer，关此原生发现和相邻原3项风险后，再由根升级当前arena-practice-native槽重做原UI；不覆写当前研究或正式/历史档。独立树固定代码合入主树前后逐文件比对，不收未审世界BOSS半成品。
