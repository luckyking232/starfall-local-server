# 星落单 APK 施工状态

最后更新：2026-12-12。阶段：目录化资源／构建／网页实现与全部本地验收完成；最终独立评审、规范PR晋级和Pages公开部署待执行。不得重做已完成资源上传或MuMu验收。原主页APK玩法范围保持。

## 已授权执行：底包目录化与网页恢复

- 用户已明确确认推荐网页方向，并要求底包目录化正式接入、资源仓库／构建／文档一起更新及完整验证。此前网页结构等待答复已解除，不再请求重复批准。
- 当前主线 feature/directory-assets-progress，从已批准设计提交d637f35出发；已发布开发者手册／研究为 PR12→13、main=f31540c、test=6ae0ebb，两者同树。后续仍功能PR→test→main，无保护绕过。
- 执行计划 docs/superpowers/plans/2026-12-12-apk-directory-integration.md 与 2026-12-12-progress-site-restoration.md。先生产codec/prepare接口和评审，再真实资源导出、跨平台还原与分批上传；网页独立任务之后接入最终证据，根负责完整验收与发布。
- 保留资产旧历史与5e1ef9f，旧本地33段移到忽略备份；新检出请求浅子模块以减少历史流量，不重写资源历史。已告知新增目录约1.86GB、预估约1.7GB代理上传（以实际pack为准）。
- 不变量：底包1703386193B/SHAab9a…；新未签名APK4194644518B/SHA3ada…；资源版本、游戏运行层及已有用户存档保持。完整验证包括新目录生成、Windows/WSL、隔离克隆、全量回归、实际构建签名与隔离MuMu断网/UI/持久化，并分别记录证据。
- Directory Task1实现4b864d0、修复d8fb11a与5f62ba8，独立directory_codec_review最终Approved，0Critical/Important。恢复覆盖、目录映射认证及Windows尾点／空格／扩展前缀和DrvFS大小写别名检查已修。报告／review diff在.local/directory-integration/task-1-*；非阻塞限制为中断导出可能留下无清单目录，读取器拒绝，重试使用新目录。
- 已验证生产导出树现已移动到E:/FallStar/starfall-standalone-assets/base/official-build23，不再位于.local/directory-integration/task1-export。manifest SHA34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93，14135输入+manifest=14136文件/1858773668B。Windows还原和204块逐字节比较、v1/v2/v3验签通过；最终5f62ba8的WSL完整还原task1-wsl-reviewed.apk同样为1703386193B/SHAab9a…。
- WSL全部922压缩流在Python3.13.15/zlib1.3.2精确匹配；最终5f62ba8完整还原已通过。冻结4b先前160.49s、峰值63668KiB；之前一次ENOMEM未复现，没有改WSL配置。/tmp临时环境跨调用不可靠，持久Linux测试环境为/mnt/e/FallStar/starfall-standalone/.local/directory-integration/linux-venv/bin/python，requirements锁定且pipcheck干净；Windows用.local/onboarding-validation/venv/Scripts/python.exe。
- 新建MuMu1“星落目录化验收”Android15，安装前官方和单机包均不存在，119G可用。新构建签名包0e499a…首次实装成功；断网1/0/0且Active default network:none后10:55:42启动PID3559，经原SDK／中文语音选择，自动准备并进入UID10001／账号Lv3主页、初始Lv1菲尼斯详情，原返回／城堡／快捷菜单已实际操作。11:03强停后新PID9178断网冷启，实际原主页和成员再次通过；profile业务字段全等、session1→2/revision3→4。原0号仍停止、其App／数据未操作。证据.local/directory-integration/device。
- 资源根从干净5e1ef9f追加10个有界提交，最终f96e28b37dc0c2bd95563bde4c46f1ef64e98db6。旧33段及旧清单已无损移入已核实绝对路径的.local/base-before-directory-5e1ef9f，无递归删除／历史重写。新schema2 inventory SHA65bd54bf56316b7e4c5e77db271799e6db7a4b3e92aac7cb3263ff1f7f220cf3，21665输入/4351672830B，最大60807890B。独立实际Git blob审计0发现；全部批次正常推送成功，匿名无凭据助手ls-remote确认完整final。源constant／shallow及gitlink已匹配完整f96提交，通过本地审计对象更新，避免再次代理下载。
- 从最终WSL还原底包实际构建unsigned4194644518B/SHA3adafd68…，zipalign -P16、维护证书v1/v2/v3及byte128均通过；signed4194765980B/SHA0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043，与既有接受签名包整包一致。独立父目录默认准备／构建已通过，311tests／55subtests通过、2项Windows符号链接权限skip，1264非签名条目逐字节一致。签名私钥只读沿用本机，不公开。
- 网页Task1提交1e7c3bf、修复d3d267e均已完成，独立最终复审Approved（0Critical/Important/Minor）。异常链接与发布排队两项已修；Pages部署队列只在源验证后进入且queue:max，部署前重查mainSHA。actionlint1.7.12尚不识别queue字段，窄过滤该诊断，其余lint／8项门禁模拟通过。真实Edge桌面1440和小屏390/320共43项浏览器检查通过，favicon冷缓存404已修；实际Pages仍关闭，待源码正常晋级main后启用并核对公开部署。
- MuMu1的唯一wlan0关闭会切断TCP ADB；管理器sh RPC不受影响。全部断网验收改用该本地管理通道，输出经base64透传保持原UTF8／PNG，不为控制而重新联网。另起过仅本任务的ADB5049对照同样失败；收尾只停这个自建server，保留全局5037及原实例。网络已恢复起点0/1/1、测试包及MuMu1已停止、自建ADB5049已停，全局5037与原MuMu0保留。

- 完整隔离验证源码bab0155d20ba48785c1b34f26e47582f4eba78e9，资源f96，工作区E:/FallStar/starfall-directory-validation/main：浅历史1、无alternates、全新venv/pipcheck、无旧APK/参考缓存、43参考、311pass/2skip/55subtests、默认unsigned3ada、1264payload等同实装signed0e。首次私有脚本漏建pytest父目录导致fixture失败，保存日志后补齐重跑已过。报告.local/directory-integration/clean-clone-validation.json。
- 新文档docs/directory-base-acceptance.md、当前开发者指南／构建／协作／研究更新齐；21组PowerShell解析和49个仓库相对链接／锚点通过。当前site12条功能／9条证据，已补真实目录/311回归/新MuMu记录；数据校验和48项site回归通过，1Win符号链接skip。最终公开浏览器检查尚待。
- 固定源码须发布标签directory-baseline-2026-12-12→bab0155，保留已实测feature提交；手册显式fetch标签，避免Squash和临时分支删除后无法checkout基线。标签与正常功能PR一同发布，不创建APK Release。最终发布后用正常文档PR补实际CI/Pages验收回执，避免长期STATE仍停留在待发布。

## 2026-12-12 前序交付（历史快照，当前以上方为准）

- 完整开发者流程已写入 docs/developer-guide.md，覆盖克隆固定版本、环境、资源、回归、打包签名、MuMu 与两种权限模式的 PR；README/CONTRIBUTING/build/collaboration 已加入口。工作分支 docs/developer-onboarding，按 PR→test→main 交付。17 组 PowerShell 示例解析、33 个本地链接／锚点核对通过；独立复核 Approved，首次断网启动顺序与三份历史设备证据区别已修正。
- 新建 .local/onboarding-validation/venv 安装锁定依赖后 pip check 干净；真实 prepare 生成43参考、组合29928B、现有 APK runtime byte128校验通过，完整213tests/55subtests通过、1Win symlink权限skip已Linux覆盖；重新核对未签名包4194644518B/SHA3adafd68…一致。证据 .local/onboarding-validation/validation.json 与 full-suite.txt。系统 Python 的其他项目依赖保持原状，本任务验证使用独立环境。
- 底包真实目录化研究已实测成功：1265普通APK文件+12868完整原bundle+5元数据=14138文件/1856304442B，最大60807890B、均<100MiB；922Deflate在Python3.13.5/zlib1.3.1 level9精确重压，无原压缩副本，两份ZIP容器元数据共222469B。重建1703386193B/SHAab9a…、204个8MiB读块逐字节相同，SDK35 v1/v2/v3验签通过。公开结论 docs/base-apk-directory-research.md；详细脚本和证据 .local/apk-directory-study。生产方案尚未迁移；跨平台压缩、准备器硬化、资源仓库追加历史成本须另验，不能把研究当作已接入。
- 用户已改变此前关闭网页的决定，要求恢复适配当前架构的进度页。旧site/progress/workflow研究已完成，.local/progress-site-study/report.md；设计为 docs/superpowers/specs/2026-12-12-progress-site-design.md。当前 Pages 仍关闭，页面结构确认问题已异步发给用户，等待答复后实现与发布；不要把此前关闭授权当作禁止恢复。沿用旧外观，按实现／宿主／设备证据分列，不虚构总完成率；根负责最终操作。

## 当前协作仓库

- 主仓库：https://github.com/luckyking232/starfall-standalone 。由原 starfall-local-server 改名，仓库 ID 1491545717 与既有提交历史保留；公开、默认 main。资源仓库：https://github.com/luckyking232/starfall-standalone-assets ，同样公开。
- 首次迁移提交 `00270b1cde29290f9b51f7d10c0e59db48192a25`，树 `a3579ca51efe647a78f57ea79b87987e5836bcb2`。先推 test 并通过托管检查，再推 main 并通过；两个分支的迁移树与子模块一致。迁移提交覆盖六个旧远端头及单机源码历史，不发布旧工程未推送的本地 test tip。
- 实际 GitHub Actions：test [48802041394](https://github.com/luckyking232/starfall-standalone/actions/runs/48802041394)、main [48802455318](https://github.com/luckyking232/starfall-standalone/actions/runs/48802455318) 均成功，`Source checks` 由 GitHub Actions app 15368 提供，126 tests / 11 subtests 通过。
- main/test 均要求 PR、Source checks、会话解决及管理员遵守规则，禁止 force push 与分支删除。test 保持 strict=true / linear=true，功能 PR 用 Squash；main 保持 strict=false / linear=false，test 晋级 PR 用 Merge，以支持后续重复晋级。配置和维护者核对要求见 config/branch-protection-{main,test}.json 与 docs/collaboration.md。
- 远端现仅 main/test 两个长期分支。已逐个核对原 SHA 及迁移祖先关系后删除 archive/legacy-offline-20261211、docs/foundation-handoff、feature/foundation、feature/local-update-bootstrap；历史标签 v0.1.0-foundation 保留。合并临时 PR 后自动删除临时分支。按用户答复关闭旧 Pages，原配置已存本地，API 已核实 has_pages=false。
- 资源子模块 resources/game 固定 `5e1ef9fff951403e3626267459708f691744530f`，最终 HTTPS URL 已提交。资源以普通 Git 保存，无 LFS/Release：7,563 个输入 / 4,196,290,578B，7,528 个增量文件保持原散文件，底包 33 段、每段不超过 50 MiB。11 个有界上传批次和匿名远端 ref 均已验证，勿重复上传。
- 原底包还原后 1,703,386,193B / SHA256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`，逐字节比较一致。inventory SHA256 `6392921a571e687e9d166adb6035d65ee124e8f42820a437228ad2c74bc881fc`。资源版本 134405862109014364 / A162.D415.O170.V6。参考视频原文件不上传，仅保留公开来源索引。
- 隔离克隆 E:/FallStar/starfall-collaboration-validation/main 不含旧兄弟项目或旧 .local 缓存，复用已校验 Git 对象以免重复下载 4GB。43 份原参考与旧 oracle 的 566,018 行反汇编一致。最终完整回归 213 tests / 55 subtests 通过，1 项 Windows symlink 权限 skip 已在 Linux 补验。实际构建未签名 APK 4,194,644,518B / SHA256 `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a`，两个工作区一致。zipalign 后 Lua offset=128，新旧包 1,264 个非签名条目逐字节相同，0 差异；本次没有新增 MuMu 安装或设备验收。
- 独立任务复核及最终 c576760 审查 Approved，无未决 Critical/Important。已修 packed 输出覆盖固定资源目录问题并新增 16 回归。剩余已记录 Minor：自定义 cache 父目录包含资源根时保守拒绝，默认 .local 布局正常；构建手册说明输入/输出目录分离。发布材料模式扫描未发现私钥、GitHub 令牌或 AWS-ID，该扫描不等于完整安全审计。
- 原仓库完整 bundle 备份位于 E:/FallStar/starfall-single-apk/.local/collaboration-migration/backups/starfall-local-server-before-migration.bundle，2,937,943B，SHA256 `3af8715b778ab200fd6b36ca98e98287ba00be76a02be4f39a20e92a5d9f5439`。完整历史 / 16 refs 已验证并在隔离裸仓库恢复、核对六头与 fsck。旧 starfall-offline 的未提交改动和旧 APK 工程均保留。
- 详细规格与逐项决定：docs/superpowers/specs/2026-12-11-collaboration-migration-design.md；执行计划：docs/superpowers/plans/2026-12-11-collaboration-migration.md；本地与远端验收：docs/repository-migration-acceptance.md。原始日志、远端保护快照、恢复证据、签名私钥及个人档案均留在忽略的本地目录。
- 网络执行经验：普通沙箱端口查询空结果不代表代理未监听。受控查询已证实 7688 监听；Windows curl/GH 走代理可用，Windows Git 失败，受控 WSL Git 走同一代理成功。WSL E_ACCESSDENIED 时保留命令受控重跑，没有 shutdown、重装或改动代理设置；凭据助手只调用现有 GH 凭据，不将令牌写入文件。

## 后续工作

从最新 test 创建临时功能分支，经 PR → test → 验证后 PR → main，资源更新固定子模块提交。功能须验证共享状态、关联界面刷新、失败回滚、导航闭环和重启持久化。战斗、抽卡、完整养成仍待开发；当前任务只完成协作迁移，不扩大功能完成声明。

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

