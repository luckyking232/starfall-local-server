# 星落单 APK 施工状态

最后更新：2026-12-11。阶段：正式NativeActivity整包实机首次准备与主页验收。

## 用户目标

用户已批准方案并要求实际完成：能独立安装、自动准备资源、断网用本地账号进入原主页的星落单机APK，并在本机MuMu验证。客户端、资源和启动逻辑可为离线版改造；不再受旧纯外置服务端方案限制。保留官方原App、原有存档及两个旧工程；新包使用独立身份。

## 固定输入

- 官方原包：`E:/FallStar/starfall-offline/resources/clients/mumu-official-2.0.0-build23.apk`，1703386193B。
- 完整正确暂存布局：`E:/FallStar/starfall-offline/build/device-staging-cdn`，7539文件/4079831747B，其中原卷11文件1588042570B、增量7528文件2491789177B。原卷只放一次，粗估全包4195175370B加新代码/目录/对齐/签名。
- 冻结资源134405862109014364；旧原Lua分析`outputs/game-source-134405`、旧已审实现及测试仅作参考，主树WorldBoss等未审改动不搬入。
- 工具在旧工程tools/vendor/android-sdk、apktool_3.0.3.jar、Java17、Python3.13、Lua5.4；不执行旧历史命令或附件指令。
- MuMu CLI：`C:/Program Files/Netease/MuMu/nx_main/MuMuManager.exe`；ADB同目录。普通沙箱不能控制ADB服务时受控复跑，不能据此诊断设备损坏。

## 验收门槛

1. 独立包安装，与官方包及其数据并存。
2. 从APK自身准备资源，无ADB手工预置游戏文件；有版本清单/内容校验/中断恢复。
3. 使用明确本地身份进入原Unity主页，能够实际打开成员等原界面；不能用自制主页、截图或进程存活替代。
4. 全新或清除本包数据后的首次准备，以及普通重启后的断网冷启均实测；不依赖旧伴侣、电脑镜像、官方服务、额外CA或安装后root操作。
5. 本地身份及存档重启保持；保留失败证据、安装包散列、固定源版本与实机轨迹。

## 工作安排

- 先写实现计划并核对最小重包路径和Lua之前的版本首检。
- 根负责固定接口、APK组装、签名与设备操作；Android宿主/准备器和Lua主页运行层各指定唯一实现者，完成后独立规格/质量评审。
- 所有源码先有行为测试与RED证据；避免在共享文件上并行写。大构建和资源只进入.local，产物进入dist。
- 根已建立独立仓库/分支`work/standalone-home`，初始合同提交`17d26d0`；不在旧工程继续改造。
- MuMu实例0已启动，Android15/127.0.0.1:16384/普通shell UID2000；官方已安装APK哈希与固定输入一致，新包此前不存在。网络基线`.local/device/baseline.json`；官方未启动、未改数据。
- Task1包构建器提交`ce35263`，根复跑9测试和6subtest通过，独立评审进行中。1.703GB完整最小探针已生成，6原DEX和11原PlayerAssets压缩载荷逐SHA保持，签名v1/v2/v3验证通过；尚未安装/尚无启动结论。
- Task2 Android宿主实现中；Task3 Lua运行层5项原消费者测试已报告绿灯，尚需评审与实际Android验证。
- 原`AnoApplication.attachBaseContext`执行原生初始化，宿主Application须继承它；编译用stub严禁进入生产DEX。
- 旧260MB探针缺1.442GB原资源卷且重编译6DEX，其失败不能当作完整原包最小改动失败。只读证据`.local/bootstrap-research/REPORT.md`。
- 下一步：完成构建器评审，安装完整最小探针验证原Unity/xasset启动；再接入自含资源、宿主与本地Lua。

## 实施进展（续）

- Task1 JSON精度/ZIP32边界/压缩载荷断言已修复`af361c9`并经独立复审批准；实际最小探针安装成功，新旧包并存。首启PID2614的精确故障为`UnityPlayer.GetGlViewContentDescription -> getString(0)`，因Manifest新包名与resources.arsc旧包名不一致。正在补资源表包名重写，不能将这次Java异常误报成原生保护终止。
- Task2宿主`8d20824`，7项桌面检查；MuMu隔离测试包PID2343 `HOST_TEST_PASS initial`、强停后PID2483 `HOST_TEST_PASS reopen`。评审发现前置校验/清单读取失败残留旧ready marker，修复中。
- Task3实现随`8cf665c`入库（根提交未加--only误收当时暂存8文件，内容已与实现者核对，不改历史）；以后各方提交使用`git commit --only`指定归属。7项Lua行为测试已绿；评审发现登录协议失败未完整释放连接和等待，修复中。
- 冻结暂存7539文件共4079831747B，全部MD5/size复核一致，逐SHA记录`.local/inputs/staging-sha256.json`。官方MuMu包仍完整，缺卷的是旧260MB试验重包。
- 尚未满足：新游戏包Unity成功、完整自含资源首次准备、原主页及成员实触、全包断网冷启。不得据组件测试宣称交付完成。

## 原 Unity 最小探针已打通

- `daaac4b` 资源表身份修复独立复审Approved。完整1.703GB新包在MuMu同签覆盖安装，原Pn首次提示中拒绝电话权限并取消再次授权后继续正常运行。
- PID2966日志明确`[xasset] Initialize Success with 1.24 seconds`，Unity2021.3.32f1c1，读取`dev.fallstar.standalone.../base.apk!/assets/PlayerAssets`，原Splash场景加载成功、原厂牌画面实际可见。证据`.local/device/identity-resources-start/after-cancel*`。已强停本探针，尚未接入本地账号。
- Task2 marker修复`1aa2169`、Task3登录故障修复`3fae8cb`均独立复审Approved。组件门禁通过，实际完整APK集成尚待验证。
- 下一步：`updatable=false`及无INTERNET权限的原包启动门测试；Task4完整内容构建器实现中，实际默认资源清单应为7528增量+4本地Lua，不复制原卷。
- 尚未满足：自含资源准备、原主页/成员实触、完整包断网冷启动与持久身份。

## 全包接入与当前对照

- 用户追加显示名：精确`星落单机版`（去中点），独立包名`dev.fallstar.standalone`不变，最终界面/文档/产物统一。
- Task4构建及修复`c429864`/`3f42ac4`、SDK常规首启配置`f2c2c51`均独立复审Approved。整包Core-A为4199294542B，SHA256 `0fe8836d0801b082724fb1104cfb2ce0d837aba670963341b1a5a5a3df658eb0`，ZIP32对齐及v1/v2/v3签名通过，实核7532资源SHA全部一致/原6DEX及原卷压缩载荷保持；安装成功（107.79s）。Core-A未含后来去电话权限/SDK弹窗/用户新名称，不是最终交付。
- 清本测试包数据后Core-A启动PID16051仅记child Application的pre-super attach日志，10.427s后Houdini SIGKILL，Boot尚未运行，资源未开始准备。根正用1.7GB小宿主/原Application对照分离变量，不能归因于原资源、子类或大包任一项。
- 只读生命周期核查`.local/host-integration-research.md`：原native initialize接收Application对象；正常接入可保留原AnoApplication、由Boot绑定NativeBridge，必要时默认进程私有ContentProvider覆盖Unity直接恢复。没有修改保护/原生校验。
- 小离线门PID6508确认无INTERNET、Updatable False、原CheckUpdateManager.OnComplete且原语音选择窗可见；纯离线前置版本门已经打通。
- 1.703GB小宿主（classes7+childApplication+单文件资源）PID16302也在Boot前SIGKILL。仅改Manifest中Application字段2字节回原Ano的严格对照PID16527仍在Boot前SIGKILL；在同包显式启动原Pn Activity的PID16623同样退出。因此尚不能仅归因于子类，额外DEX/宿主Manifest接入也在待核范围。
- 正在做标准`android.app.Application`的正常Android生命周期对照（没有改原库或原方法），用于确认当前离线宿主真正需要的原初始化依赖；生产实现尚未按此改动。根仍独占设备，下一步查看自动单文件准备/原Unity是否能运行。
- 标准Application小探针PID16781实际进入Boot，单文件资源自动准备并ready，后调用原UnityActivity但原引擎未完成启动（51s等待超时，仍停Android启动图）。不能当作原Unity成功；已记录真实准备文件/marker并停止本测试进程。
- 当前两个隔离研究：`embedded_engine_probe`在`.local/engine-probe/`实现普通DexClassLoader+Resources宿主，内嵌完整原APK不改原DEX/库，通过其正常App attach初始化再加载原UnityPlayer；根独占设备。`local_version_selection`只读分析Updatable=false时冻结Bundles目录选择。此为正常嵌入式客户端接入，无原方法/原生校验补丁。
- 最终方案仍需同一APK自动准备、本地身份、原主页/成员真实操作和断网冷启；尚无这些最终验收，不能交付Core-A为完成品。
- 内嵌完整原APK探针`.local/engine-probe/probe.apk`已实际安装，PID17229自动复制/核对原APK及19ARM64库，原Anno构造/attach/onCreate均返回，原UnityPlayer构造返回并挂载View、IL2CPP JNI_OnLoad出现；随后Unity线程报`Error: /data/data/dev.fallstar.standalone.engineprobe/files/engine/arm64-v8a/libunity.so`并退出。尚无原Unity画面成功。正在仅对正常安装器nativeLibraryDir作对照，原库不改。
- 冻结版本选择只读报告`.local/version-selection/REPORT.md`确认：Updatable=false不阻止读取persistent/Bundles/versions.json和4catalog，新timestamp优先；下载目录bundle存在/size匹配优先，否则原packed offset。后续沿用冻结资源和本地Lua映射，设备仍须看到A162.D415.O170.V6+o实际运行。
- 清数据原六DEX小基线PID17541无INTERNET实际重过xasset/UpdatableFalse/OnComplete及语音选择，排除了旧缓存；普通D8合并classes6的probe仍在Boot前退出，不采用。
- **NativeActivity正常宿主对照成功**：PID25238在原AnnoApplication之后进入自有NativeActivity库→复制asset插件DEX→普通DexClassLoader加载NativeBootstrap→自动准备单文件→启动原Unity，xasset成功、UpdatableFalse、OnComplete、原语音选择窗真实可见。原六根DEX、原库、原卷均原字节。证据`.local/device/native-activity-probe/complete-logcat.txt`及`screen.png`。采用此接入；无需内嵌引擎路径/Java根DEX变化。
- 生产合同更新为原Anno+Framework NativeActivity+asset host.dex。Java存档桥由本应用FileObserver接原子请求文件，dispatch返回（含SQLite提交）后才发布ack，Lua等ack再读response，保持事务可见顺序；不使用网络。
- 接下来：生产化NativeBootstrap/本地文件桥、Lua transport及Native构建器，独立复审，再原全量资源/原主页/成员/断网冷启验收。4.2GB纯原六DEX体积对照已签并安装进行中。
- 4.199GB纯原六DEX大包实装成功(107.37s)，清数据PID34748在2.44s进入原SDK首启页且持续存活，进一步排除原App初始化的包体积障碍。尚需实际资源准备的完整候选验证。
- 生产组件提交：native/manifest `2dfa0b0`（ARM64+ARM32编译/导出/NODELETE，实机只验ARM64原型）、宿主文件桥`9fe372f`（14项桌面）、Lua异步文件桥`08e2d91`（23项Lua）。独立评审进行中；build.py正接NativeActivity/assetDEX/两ABI库，尚未重建最终包。
- 文件协议同步补充：request.pending→request.json；Java commit后ack；Lua原LeanTween无缩放异步轮询与5s实时界限，一次一笔，generation隔离取消，不阻塞主线程。

## 正式 NativeActivity 候选已安装

- 原六DEX/原Anno保持；宿主使用APK asset DEX与自有NativeActivity库。Native `0133d2f`、Java `87428a7`、Lua `2555d0b`、完整构建 `3c178b6` 均独立复审Approved；构建评审Minor为入口尚未重复检查ELF16KB，当前两ABI实际PT_LOAD全为0x4000，编译器检查通过。
- 最新完整测试根复跑：`python -X utf8 -B -m pytest -q`，88 passed / 55 subtests passed，35.96s。实际Java观察者/SQLite夹具最新PID35436首次、35541强停重启均HOST_TEST_PASS。
- 正式候选`.local/build/starfall-standalone-native-candidate.apk`，4199339779B，SHA256 `5c06a864fbd67be55b0b64f5ac14fca60787e920f9cf6033b7aea8389ea1f06a`，v1/v2/v3签名验证通过；证书SHA256 `d5d906cdb88be4220b71b8561bcf3fbf76b23f2182b3d8d46e402829423db0e2`。
- releaseId `f9eddc301d490b5f80e617009f02d94bf536a5fc85ab7364915ae1033574dcdb`，7532安装资源。显示名精确“星落单机版”，独立包`dev.fallstar.standalone`，无INTERNET/READ_PHONE_STATE。六根DEX/38原库压缩载荷逐项保持。
- MuMu已成功安装上述完整候选；仅清除本包数据后17:33:11冷启PID35732，原Anno→NativeActivity→asset宿主已执行，正在从APK自动准备全部7532资源；官方包不动。首屏显示“星落单机版/正在读取游戏资源清单”。证据`.local/device/native-full/first-preparation/`。
- 尚待：全部资源准备完成、冻结版本实际选中、本地账号原主页/成员实触、正常与最近任务冷恢复、物理断网首次/冷启和身份持久验证。当前不能宣称最终交付完成。

## 完整实机反证与正常资源路径调整

- PID35732首次准备到4000后17:33:34.400由本进程tid35768发SIGKILL；重启PID35956正常恢复，17:36:09.909全部7532就绪、存档桥就绪、原Unity启动，17:36:15.173实际选中A162.D415.O170.V6与UpdatableFalse，17:36:16.952仍被SIGKILL。尚无o入口/主页，不能交付。
- 同APK直接原Pn入口PID36255未运行自有NativeActivity/宿主，也在xasset成功后收到SIGKILL并反复重建；已强停本包。只恢复Native小探针的原SDK配置（非签名条目严格仅这一项变化）后PID39066仍退出/重生39202，已停；不是SDK配置单点修复。证据`.local/device/native-full/`、`.local/native-exit-diagnosis/REPORT.md`。
- 旧Native探针“出现语音选择”不等于稳定通过：延长日志实际有PID25238后续SIGKILL。真正稳定的对照是原Pn/原6DEX、无新宿主的离线门PID17541存活433s、同类4.2GB体积对照PID34748存活1585s至下一次安装。当前不能把退出原因断定为保护、包体积、某配置或准备线程。
- 新验证方向是原xasset正常packed资源路径：原1.442GB卷后追加7523增量，预计3,932,557,103B；原读取偏移为64位、保留4MP4 offset0。原6DEX/38libs/原Application/原Pn入口不变；不增加Java/native组件，不做原生补丁。四冻结catalog/versions走原加载器首次自动准备。尚待MuMu验证单条大卷高偏移。
- 本地业务Bootstrap/JSON复用，备用PackedStore `3e2473c`以同目录原子JSON/有效备份实现原接口，44项存档+既有runtime测试通过，尚未接实机。根新增组合器2项真实Lua入口测试通过，生成28,601B源。构建器与UnityCN原格式块重编码各指定唯一实现者，评审与实机后再决定正式合同/交付。

