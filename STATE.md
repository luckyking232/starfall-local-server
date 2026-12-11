# 星落单 APK 施工状态

最后更新：2026-12-11。阶段：原主页APK及导航修复验收完成；当前按用户已批准清单执行多人协作仓库迁移，不继续玩法开发。

## 协作迁移执行指针

- 用户已批准完整清单。Task1/2/3/4/5本地验收及最终分支复核全部通过，最新审查c576760 Approved，无未决Critical/Important，开始主库切换。输出目录保护752c1cf已新增16回归，Source checks同步86cffd6；实际门禁Linux126/11，Windows125/11+1已Linux覆盖的权限skip。
- 独立工作区 `E:/FallStar/starfall-standalone`，分支 `work/collaboration-migration`，从单机工程 `62b27db` 克隆；旧工程及其未提交工作保留。
- 网络更正：普通沙箱端口查询空结果不代表代理未监听；受控查询已见 7688 监听、Windows curl 经代理返回200。Windows Git 连接失败，受控 WSL Git 经同一代理成功列出全部六个远端分支，后续网络 Git 使用该通路。WSL 普通沙箱 E_ACCESSDENIED 后已保留原命令受控重跑，没有更改 WSL 状态。
- 旧仓库完整备份与恢复验证已完成，实际备份仍在 `E:/FallStar/starfall-single-apk/.local/collaboration-migration/backups/`。
- 实现计划052ba93；Task1完成bec5038+2eeb3d3，独立Approved，不要重做。Task2完成3248c516+d80cbeb（基线b392fbe），独立复核migration_portable_review PASS/Approved，无Critical/Important；初三Minor已修。全191tests/55subtests在3248通过，最新默认pin/目录联接保护18/18及真实prepare在d80通过，Windows一个symlink缺权限已Task1用WSL补验。43参考与旧oracle566,018行（529,978非空）匹配；runtime/seed未变。Task2残余Minor：自定义cache父目录含资源子目录时保守拒绝，默认.local布局正常；Task3注明输出/输入目录需完全分离，最终评审带此记录。
- 真实底包已33段分拆并还原至 `.local/inputs/mumu-official-2.0.0-build23.apk`，1,703,386,193B，SHA256与固定ab9a...相同；独立流式逐字节比较原文件和还原文件完全一致。证据 `.local/collaboration-migration/base-roundtrip.json`。资源根 inventory.json 已生成，7,563输入项，schema/接口在Task2上下文明确。
- Task4资源本地版本已完成：`E:/FallStar/starfall-standalone-assets` main=`5e1ef9fff951403e3626267459708f691744530f`，11个有界提交。独立审核 `/root/migration_assets_audit` Approved，无问题：7,563已提交输入 / 4,196,290,578B逐Git blob验证SHA256、7,528MD5匹配原目录，33已提交分段聚合SHA正确，全部filter禁用、无LFS。完整审计 `.local/collaboration-migration/tasks/task-4-review.md`。资源工作树干净。
- 子模块resources/game固定5e1ef9f，最终HTTPS URL，已随35b817d提交。Task3文档/CI提交5135095+086890b，独立migration_docs_review PASS/Approved。明确维护者核对test来源和CI变更，Source checks来源预检不宣称不可绕过的安全边界；README精确列出移除INTERNET/READ_PHONE_STATE，保留网络状态查询权限。Linux空资源源码门禁110+11通过，Windows109+11+1权限skip，actionlint通过。
- 公开资源仓库 `https://github.com/luckyking232/starfall-standalone-assets` 已完整上传11批，最终main=5e1ef9fff951403e3626267459708f691744530f，每批远端ref核对成功，匿名Git请求再验同SHA。会话58866已成功结束，不要重新上传。日志/状态 `.local/collaboration-migration/resource-upload-*`。实际普通Git输入4.196GB，已提前告知代理用量。
- 隔离克隆 `E:/FallStar/starfall-collaboration-validation/main` 没有旧同级工程或原.local缓存，用本地Git对象避免重复4GB下载，标准SDK/Lua显式配置。初验197/55+1skip及实际4194644518B APK；新增保护后快进675e5a6全量最终213 tests/55subtests通过，1Windows symlinkskip已Linux补验。两工作区未签名SHA完全相同3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a。原证据clean-clone-run.txt/clean-clone-validation.json，最终完整结果另补final-clean-clone-run.txt；目录守卫不改生成字节。
- 真实新APK已zipalign，Luaoffset128/29928B通过；与旧dist验收签名包0e499a...的1264个非签名非目录条目逐字节完全一致，0差异。证据apk-content-equivalence.json。未做新设备安装或新增MuMu验收。公开结果见docs/repository-migration-acceptance.md。
- 主树跟踪材料完成私钥/GitHub令牌/AWS-ID字面模式及产物后缀检查，无匹配；最终评审亦扫描47个源历史修订。此为发布材料检查，不等同完整安全审计。证据publication-scan.json和final-review.md。
- main/test 分支保护已通过代理用 GitHub CLI 保存到 `.local/collaboration-migration/remote-before`，当前无未合并PR。WSL Git凭据助手已只输出布尔值验证可用，凭据未写入文件；助手脚本在忽略的.local中。
- 主库已改名 `luckyking232/starfall-standalone`，原仓库ID1491545717保留，公开、默认main，delete_branch_on_merge=true，has_pages=false；本机origin已更新。main/test内容与四个旧分支此刻尚未改、保护未动。rulesets=[]。旧main/test均enforce_admins=true、strict=true、Foundation checks、PR0、conversation_resolution=true；main linear=false、test linear=true。已审目标payload config/branch-protection-{main,test}.json 保留所有其他保护、改Source checks app15368、main strict=false、test strict/lineartrue。实际普通FF切换用.local/collaboration-migration/cutover-branch.ps1：短暂关闭管理员强制并finally恢复，再在托管check/app核对后应用目标payload。
- 已受控WSL从公开旧主库fetch全部六个最新远端头到本机refs/migration/legacy/*，与原快照SHA相同，尚未生成迁移祖先合并提交。保留的五个独立旧tips为旧main与四个额外分支（旧test是旧main祖先）；最终迁移提交须再带当前新代码祖先，保证六头都可追溯。
- 用户已明确回复“关闭旧展示站”。原Pages配置已存.local/collaboration-migration/remote-before/pages.json，执行DELETE成功，GET已404；未删除代码/标签/历史。主库改名后再核实has_pages=false。Pages事项已完成，不再等待答复。

## 协作仓库迁移：方案确认中

- 用户要求把当前成果替换发布到 `luckyking232/starfall-local-server`，先 `test` 后 `main`，清理其他远端分支；计划单独建立资源仓库并桥接到主仓库，同时讨论改名。用户明确要求多轮交流敲定，当前先核对和澄清，不执行远端改名、覆盖或删除。
- 当前成果源码基线为本仓库 `4c4ed44` / `work/standalone-home`；本仓库尚无 remote。旧 `starfall-offline` 仍有未提交工作，迁移不能把未验收功能、账号凭据或个人存档混入发布内容。
- 远端当前公开、默认分支 `main`。`main`、`test` 均受保护：强制管理员遵守、要求 PR 和 `Foundation checks`、禁止 force push。连接器不能读取保护详情，已用本机已登录 GitHub CLI 只读核实。
- 额外远端分支为 `archive/legacy-offline-20261211`、`docs/foundation-handoff`、`feature/foundation`、`feature/local-update-bootstrap`。执行清理前保存现有 refs 的本地备份；还未删除任何分支。
- 可复现缺口：`tools/build.py`、`tools/build_packed.py`、`tools/patch_packed_login.py` 与部分测试仍从兄弟目录 `starfall-offline` 读取工具源码、冻结原包/资源、原版 Lua 和 Android SDK；只推当前跟踪文件加 AB 资源不能让新开发者直接构建。迁移范围须补齐必需依赖并验证干净克隆构建。
- 资源分类：官方原 APK 1,703,386,193B；暂存目录 7,539 文件 / 4,079,831,747B，其中 PlayerAssets 1,588,042,570B 已在原 APK 中，Bundles 2,491,789,177B。资源仓库应保存去重后的固定构建输入，避免同时提交原卷、展开卷及最终 APK。
- 资源仓库实际核对：Bundles 7,528 文件，最大 16,902,362B，无超过 50MiB/100MiB 的单文件，可按原文件走普通 Git；原 APK 需单独方案。GitHub 官方文档当前 Free/Pro 含 10GiB LFS 存储及每月 10GiB 下载流量，所有下载计入仓库所有者；全输入约 3.907GiB。
- 用户已确认名称 `starfall-standalone` 与 `starfall-standalone-assets`，两个仓库均公开，资源全部放 GitHub、优先免费；AB 资源不打包，按原始散文件建立普通 Git 仓库并上传。
- 原 APK 内仍有 `assets/PlayerAssets/playerassets.assets` 单文件 1,442,004,298B，直接解压也不能令全部文件低于普通 Git 限制。原 APK 整体需无损分段，不能直接作为单个普通 Git 文件上传。GitHub 当前单次 push 上限 2GB，首次资源上传需按依赖顺序分批提交并推送。
- 官方 APK 是构建输入，当前脚本先校验固定 size/SHA，再读取并保留原六 DEX、38 库和原资源前缀，叠加冻结增量 AB、自有 Lua、身份/权限调整后输出新单机 APK。运行时安装最终单机 APK 即可，不要求官方 App 或原 APK 另行存在。
- 用户已确认底包采用无损分段、构建前自动还原，沿用现有打包流程；AB 保持散文件。两类输入均使用普通 Git，不使用 LFS 或 Release。现有构建依赖完整底包 SHA 及原压缩载荷，分段方案须在实现后证明还原 size/SHA 与原包相同，并完成构建验证；当前仅讨论，未实施。解包目录方式未采用。
- 用户已确认桥接采用 Git 子模块：主仓库固定资源仓库某次提交，支持一条命令拉齐。
- 用户已确认保留旧远端提交历史，追加迁移提交覆盖当前文件；不替换成单机项目单独历史，也不重建初始提交。当前文件换为单机项目后，只保留 `test`、`main` 长期分支，额外四个远端分支按原授权清理。
- 已从现有本地 `starfall-local-server` 仓库生成完整 Git bundle 备份，路径 `.local/collaboration-migration/backups/starfall-local-server-before-migration.bundle`，2,937,943B，SHA256 `3af8715b778ab200fd6b36ca98e98287ba00be76a02be4f39a20e92a5d9f5439`。GitHub 连接器已重新获取六个远端分支，均与本地 origin refs 一致；另包含本地尚未推送的 test 提交以保留旧工作。`git bundle verify` 返回 is okay / complete history，16 refs；恢复到隔离裸仓库后六个远端头全部匹配，`git fsck --full --no-dangling` 通过。包含旧 foundation tag，没有删除历史标签的授权。
- 早期 Windows Git 无法连接代理；普通沙箱端口查询空结果不代表未监听，已更正。受控 WSL Git 和 Windows curl 均已验证代理可用，后续按此通路处理，不需要据错误判断关闭或重启代理。
- 用户已确认今后协作流程：临时功能分支经 PR 到 test、验证后到 main，合并后删除临时分支；test/main 为仅有的长期分支。本次迁移仍按用户要求先 test 后 main。
- 用户已确认不上传实机参考视频原文件（原目录64文件 / 5,219,583,278B），本次只留参考索引与公开来源。现有主仓库自有代码使用 MIT，原 NOTICE 另列协议研究引用及游戏素材归属，迁移时保留适用署名。
- 所有逐项选择及书面规格已由用户确认，当前已进入实现计划执行；远端尚未修改。
- 截至本轮没有修改远端内容、分支保护或仓库设置，没有大资源上传，也没有继续开发游戏功能。

## 当前执行指针

- **交付文件**：`dist/starfall-standalone-home.apk`，4194765980B，SHA256 `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043`。复制副本逐SHA一致，已安装MuMu；说明、校验和、原UI截图同在dist。完整验收见`docs/standalone-home-acceptance.md`。当前只完成本地原主页、基础成员浏览与公共导航，不代表完整战斗/抽卡/养成等系统已实现。
- 历史6e27候选因用户指出返回等UI缺失撤回，归档`.local/previous-candidates/navigation-incomplete-6e27.apk`。原CommonResource资源完整，原因是跳过教程却创建1级账号，原JUMP_HOME/DETAIL/BACK皆Lv3门槛被静默隐藏。原教程前5关累计25经验自然升到3级，证明跳教程首页最低起点应为3级。
- 修复`eb6c4c1`：seed账号3级、从三项BaseFeature原配置求最低起点，已有低级档CAS保存后才开启session；无marker、无奖励/关卡修改、高等级不降。59聚焦测试通过，独立复审Approved。组合源29928B，实际升级保留当前用户档，备份在`.local/device/navigation-fix/`。
- 导航修复APK已签并同签覆盖安装，SHA256 `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043`，4194765980B；交付副本逐SHA一致。当前运行PID55121，旧profile只变actor.level 1→3（全字段断言通过），原UID10001/createStamp1796984121及其余字段保持，revision/session 5/3→7/4。
- 全套根复跑133 passed/55subtests（105.60s），独立导航复审Approved。18:46–18:49 原返回按钮已实点详情→成员→主页；快捷菜单实际展开，返回先收起且停留成员；详情原城堡按钮直达主页。`.local/device/packed-full/navigation-*`为实际图和日志。
- 修复版物理断网冷启18:49:45–18:50:25，PID57654，前后airplane1/wifi0/data0、无默认网络；实际原Home和带导航的成员、详情，完整profile保持，仅revision/session 7/4→8/5，原UID10001/createStamp1796984121。网络最终0/1/1恢复。`.local/device/navigation-offline-cold/`保存证据，未清现有用户档。
- 用户纠正记入CORRECTIONS：界面验收必须含返回/主页等公共导航和进出闭环。修复前的UI通过结论撤回，物理断网与资源自含证据仍按原候选单独保留。
- 当前生产入口是`tools/build_packed.py`，合同schema2；原AnoApplication/原Pn入口/六DEX/38原库保持，Lua/全部冻结资源走原xasset packed卷，已在MuMu实际进入原主页、成员与菲尼斯详情。下文NativeActivity为保留的历史尝试，不能再当正式启动路线。
- 首个纯资源候选529a734b...已在PID39627完成真实UI、PID43666普通冷启session1→2且UID10001/createStamp1796983346保持。
- 实机发现原SDK会重复电话授权说明，`ed45ac4`只去掉READ_PHONE_STATE，SDK配置原样保留；独立复审Approved（其余34权限节点保持）。最终候选SHA256 `6e27f8982c29cebae32e67cbc825085b11079501b12ccced018f74c80209d865`，4194765980B，签名v1/v2/v3及Lua offset128已过，正在同签覆盖安装。
- 最新根完整测试127 passed/55 subtests（63.25s，权限最后delta另50测试/55子项通过）。最终包待：物理断网清数据首次、断网冷启、最近任务冷进程恢复、最终原UI与身份核验、交付文件复制。
- 已完成可恢复断网预演：Android airplane=1/wifi=0/data=0、Active default network:none，ADB短暂closed；内置脚本自动恢复airplane=0/wifi=1/data=1并回连。正式验收脚本只推送网络测试控制，没有手工预置游戏资源。证据`.local/device/network-probe/`。
- 最终权限候选6e27...的完整测试128 passed/55subtests；物理断网清数据首次18:14:42–18:15:41与断网冷启18:17:48–18:18:29均实际原Home/成员/详情，前后无默认网络；profile revision3/session1→4/session2、profile全部字段保持。最近任务旧进程49108真正结束后同Task47恢复Unity PID52004，revision5/session3、同UID及createStamp，实际原Home。桌面官方“星落”和“星落单机版”并存截图已留。官方APK最终SHA及原安装更新时间保持，测试夹具三包已移除，网络0/1/1恢复。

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

## 纯资源完整候选已构建

- 原资源编码器`ff943dd`只重写LoginScriptList槽所在块/长度和目录信息，仍保留原UnityCN参数/flags，其他13718 TextAssets及159块密文字节逐项不变。最新补丁7897645B（+15B），SHA256 `f524bbf9bbe11db1293d87ec859add14433cc58870e330a31b1ee3de60801e65`。
- 构建器`0beca3c`将单个扩展卷放在所有其他成员后，以保留原代码的小绝对偏移。原入口/原SDK配置/电话声明保留，仅去INTERNET；first STORED `assets/standalone.lua`用Android0xD935 alignment128字段，经真实zipalign+签名小样仍固定data offset128。
- 存档业务恢复修复`a6ec82e`、根组合器`f70e5d8`共用Bootstrap.validProfile；合法信封但角色字段坏的main可回退有效backup，拒绝非有限/超signed64种子。独立复审Approved，24聚焦测试通过，真实组合入口坏主档+发布失败复现仍保有效backup。
- 根已冻结并运行全套121 passed / 55 subtests passed（52.54s）。组合源28945B，SHA256 `73d3d3e0495b5663e1f5e4431570f0531286cfb5dc7dbc8ce8c90038d16e55d9`。
- 完整unsigned已成功：`.local/packed-build/starfall-packed-unsigned.apk`，4194643548B，ZIP32余100323747B。扩卷3932557118B，SHA256 `bc12d3528bfaf5054cbe8c274d7c5603ae545e3861ce546a243b4c8c5e7c0f5c`，卷基址261968713，原DEX/libs/SDK/videos最高payload起点260085189。
- 资源独立评审核对unsigned全部20391正偏移（5308个>=2GiB）回读UnityFS、原12872索引保持、冻结版本/四catalog原字节、1254普通原成员压缩payload保持；当前候选内容符合。工具评审仍有2 Important：direct-script导入失败、外部patched override未严格限定原字节，已交唯一实现者修复；当前实际overlay由锁定原源确定性编码并有精确SHA回读。此修复只加构建入口校验，不能因此跳过最终复审。
- 正在签名，随后清除仅本独立包数据，从原入口实测高偏移/入口/本地主页。尚未满足原主页与断网验收，勿交付未验候选。

