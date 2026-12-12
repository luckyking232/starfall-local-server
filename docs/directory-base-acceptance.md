# 目录化底包与进度页接入验收

2026-12-12。本页记录分仓前从固定分段切换到真实目录输入时的验收。该版从原 APK 文件、完整 Unity bundle 和小型容器元数据无损重建原包，生成的单机 APK 与此前验收包整包一致。公开进度页分别登记实现、宿主检查和设备结果。当前布局与命令见[底包分仓验收](base-program-migration-acceptance.md)和[构建手册](build.md)。

## 固定复现基线

| 项目 | 身份 |
| --- | --- |
| 已验证源码 | `bab0155d20ba48785c1b34f26e47582f4eba78e9`，固定标签 `directory-baseline-2026-12-12` |
| 资源提交 | `f96e28b37dc0c2bd95563bde4c46f1ef64e98db6` |
| 资源版本 | `134405862109014364` / `A162.D415.O170.V6` |
| 总清单 | schema 2，SHA-256 `65bd54bf56316b7e4c5e77db271799e6db7a4b3e92aac7cb3263ff1f7f220cf3` |
| 底包目录清单 | `apk-directory-v1`，SHA-256 `34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93` |

固定源码标签保留当时的构建源码和资源引用。可在新的检出中执行以下命令，随后使用该标签内的 `docs/developer-guide.md` 和 `docs/build.md` 准备、构建与签名。

```powershell
git clone https://github.com/luckyking232/starfall-standalone.git starfall-directory-baseline
if ($LASTEXITCODE) { throw 'source clone failed' }
Set-Location starfall-directory-baseline -ErrorAction Stop
git fetch origin tag directory-baseline-2026-12-12
if ($LASTEXITCODE) { throw 'fixed source tag fetch failed' }
git switch --detach directory-baseline-2026-12-12
if ($LASTEXITCODE) { throw 'fixed source checkout failed' }
git submodule update --init --recursive --depth 1
if ($LASTEXITCODE) { throw 'fixed resource checkout failed' }
git -C resources/game rev-parse HEAD
```

| 产物 | 字节数 | SHA-256 |
| --- | ---: | --- |
| 无损还原的官方底包 | 1,703,386,193 | `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad` |
| 默认构建的未签名 APK | 4,194,644,518 | `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a` |
| 本轮签名、实装 APK | 4,194,765,980 | `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043` |

## 资源目录与历史

```text
resources/game/
  inventory.json
  base/official-build23/
    manifest.json
    apk/                          原 APK 路径和文件内容
    bundles/<md5前两位>/*.bundle   完整原 bundle
    metadata/local-header-records.bin
    metadata/signing-and-central-directory.bin
  frozen/                         固定增量及 staging-manifest.json
```

底包目录含 1,265 个原 APK 文件、12,868 个完整 bundle、两份二进制容器元数据和一份清单，共 **14,136 文件 / 1,858,773,668 字节**。原 APK 的大资源卷按真实 bundle 边界展开；四个视频本来就是独立文件。容器元数据共 222,469 字节，不含压缩载荷副本或签名私钥。

总清单覆盖 **21,665 个构建输入 / 4,351,672,830 字节**，不计总清单自身及根说明文件。冻结子树的 7,529 条记录（7,528 个增量文件加暂存清单）与旧提交共用同一 Git 树对象。独立审计从 Git 对象流式读取每项内容，大小和 SHA-256 全部匹配，无缺失或额外输入。最大文件为原视频 60,807,890 字节，无 LFS 指针或字节转换过滤器，APK 内文本保持二进制属性。

10 个有界普通 Git 提交已逐批正常上传并核对远端，最终提交又以无凭据助手的匿名 `ls-remote` 验证。旧 `5e1ef9f` 仍是祖先，33 个分段已移出当前树；本机原件移入忽略备份，没有重写历史。新检出用浅子模块，避免连同旧分段历史一起下载。已有完整克隆不会自动缩小。

## 完整验证

| 范围 | 实际结果 |
| --- | --- |
| Windows 底包还原 | CPython 3.13.5 / zlib 1.3.1；与原件按 8 MiB、共 204 轮逐字节比较一致，原 v1/v2/v3 签名通过 |
| WSL 底包还原 | CPython 3.13.15 / zlib 1.3.2；最终生产 codec 完整重建大小和 SHA 一致，922 个原 Deflate 流也逐项匹配 |
| 隔离浅克隆 | 新工作树和全新虚拟环境；资源提交固定、浅历史计数 1，取消对象借用后无 alternates；未复用旧 APK 或参考缓存 |
| 默认准备 | 不传资源或底包覆盖参数，完整校验新资源并生成原底包与 43 份 Lua／配置参考，`pip check` 干净 |
| 全量回归 | **311 passed、55 subtests passed、2 skipped**，63.53 秒；两项跳过为 Windows 创建符号链接权限，分别位于进度工件及历史分段测试 |
| 默认 APK 构建 | 7,523 个追加 bundle，扩展卷 3,932,557,118 字节；未签名整包大小和 SHA 与表中基线一致 |
| 内容比较 | 新默认未签名包与本轮实装签名包的 1,264 个非目录、非签名条目逐字节相同，0 差异 |
| 签名与入口 | Build Tools 35.0.0 `zipalign -P 16`，维护证书 v1/v2/v3 通过；运行层 29,928 字节，仍位于 APK byte 128 |

隔离验证位于独立父目录，不存在旧项目兄弟目录供工具隐式读取。SDK 35、JDK 17、Lua 5.4.8 和 LLVM 23.1.4 使用显式或标准安装路径。为避免重复代理下载大型资源，克隆时临时以已审计的本地 Git 对象作缓存，随后 dissociate；仓库记录的来源仍为公开 HTTPS URL。

两项符号链接行为已有 Linux 专项证据，最新托管 `Source checks` 还会运行相应源码测试；完整资源构建和设备操作由本地验收覆盖。首次全量回归曾因私有验证脚本漏建 pytest 临时目录父目录而失败，补齐后同一固定克隆重跑通过，原失败日志保留。曾有一次 WSL 原型还原出现 ENOMEM，冻结源码重试及最终 codec 还原通过，没有修改 WSL 配置。

## 新 MuMu 断网验收

本轮新建隔离实例「星落目录化验收」，Android 15。安装前没有官方包和单机包，从新构建实装表中的签名 APK，安装成功。原 MuMu 0 号实例始终停止，没有操作其应用或数据。

1. 首次打开游戏前开启飞行模式、关闭 Wi-Fi 和移动数据；记录 `1/0/0`、`Active default network: none`，游戏仍为未启动状态。
2. 10:55:42 启动 PID 3559，完成原 SDK 条款与中文配音选择，由包内资源自动准备，原 xasset 选择 `A162.D415.O170.V6`，进入本地 UID 10001「单机玩家」、账号 3 级的原主页。
3. 实际打开成员和初始 1 级菲尼斯详情，点击原返回回到成员、城堡回主页，并展开原快捷菜单、使用城堡返回主页。每一阶段都记录持续断网状态。
4. 强停确认 PID 为空后，11:03:50 冷启动新 PID 9178，实际再次进入原主页和成员列表。业务 `profile` 全部字段与冷启前相同，UID、昵称、账号等级、创建时间及角色保留；仅会话 1→2、存档修订号 3→4。
5. 验收后停止测试包，恢复测试实例原网络 `0/1/1`，关闭该实例及仅本任务新建的 ADB 服务。原全局 ADB 与原实例保留。

该 MuMu 的唯一虚拟 Wi-Fi 关闭后会中断 TCP ADB。断网期间使用 MuMu 本机管理通道操作和取证，输出经 Base64 保持原始 UTF-8／PNG，没有为控制设备而重新联网。复现方式见[设备流程](developer-guide.md#8-安装到-mumu-并验收)。

本次新增的是目录化输入对应 APK 的全新断网首次和冷启证据。历史 `6e27…` 候选仍标为撤回；同签升级、旧档迁移等历史范围继续见[原主页验收](standalone-home-acceptance.md)，不把历史轨迹冒充本轮实测。战斗、抽卡、完整养成与其他业务系统仍待开发。

## 进度页与交付检查

页面沿用深蓝与浅绿，从一个结构化 JSON 登记 12 条功能，不提供虚构的游戏总完成率。实现状态、宿主验证、设备验证分开，证据保留各自产物、日期与范围。静态工件只含 HTML、CSS、JS、公开进度、LICENSE，正式部署可加一份源码 SHA／运行链接元数据，不打包游戏资源。

本地独立 Edge 158.0.4370.61 在 1440×1000、390×844、320×740 三个视口通过 **43/43** 项实际浏览器检查：搜索与分类取交集、清空和空结果、展开证据、键盘与触摸、缺数据报错及恢复、子路径与 LICENSE。正常冷加载无控制台错误、第三方请求或横向溢出；320px 的长包名会换行，内容完整。

源码按功能 PR → `test`（Squash）→ `main`（Merge）交付，两个长期分支的 `Source checks` 和 PR 保护保持。Pages 只接受规范工作流中已通过检查的当前 `main`，打包后进入保留等待项的部署队列，发布前再次核对 `main` SHA。GitHub 实际运行及部署元数据是远端发布证据；本地浏览器检查不替代公开站点验收。

公开页面：[星落单机版开发进度](https://luckyking232.github.io/starfall-standalone/)。其页脚标出部署源码和运行记录。[Actions](https://github.com/luckyking232/starfall-standalone/actions)保留托管检查与发布结果。维护者的原始构建、比较、浏览器和设备记录保存在忽略的 `.local/directory-integration/`、`.local/progress-restoration/`；APK、原始设备日志、个人档案和签名私钥不上传。

## 公开发布验收基线

本节记录首轮实际发布的固定基线。之后的文档回执沿同一 PR 和 CI 流程同步，最新部署源码以站点页脚及 `deployment.json` 为准；以下 SHA 是可追溯的验收版本。

| 项目 | 公开记录 |
| --- | --- |
| 功能进入 test | [PR #14](https://github.com/luckyking232/starfall-standalone/pull/14)，Squash 为 `c0771a87183d2a055726f1633c85c79f71165e26` |
| test 晋级 main | [PR #15](https://github.com/luckyking232/starfall-standalone/pull/15)，Merge 为 `3dc0ef96209bc5b999bc8cceed9a793ec6265f7c` |
| 相同集成树 | main/test 树均为 `bdb07d0ca875cabd8d96ac0aa77cbc412b68c2bb`，资源 gitlink 均为 `f96e28b` |
| 托管源码检查 | [PR 检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48925148109)、[test 检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48925304437)、[晋级 PR 检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48925401016)、[main 检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48925596003)全部成功 |
| 首次 Pages 发布 | [运行 48925661832](https://github.com/luckyking232/starfall-standalone/actions/runs/48925661832)，打包与部署作业全部成功，发布源 SHA 精确为 `3dc0ef9…` |
| 固定源码标签 | 无凭据的新浅克隆取得 `directory-baseline-2026-12-12`，HEAD 为 `bab0155…`，子模块 gitlink 为 `f96e28b…` |

test 与 main 的托管源码检查各通过 **217 tests / 11 subtests**，跳过的 **8 项均为 Windows 专用路径用例**。Windows 因符号链接权限跳过的两项行为在 Linux 门禁中通过。源码检查没有拉取大型游戏资源。

Pages 已恢复为公开 HTTPS、workflow 构建，无自定义域名，`github-pages` 环境仅允许 main 分支。六个线上文件均匿名返回 HTTP 200，五个静态源文件与已验收源码逐字节一致，部署元数据的 SHA 和运行链接也匹配。公开 Edge 在 1440、390、320 px 三种视口通过 **46/46** 项实际交互检查；18 个去重公开链接均 HTTP 200，三个 GitHub 片段锚点与源码标题匹配。受控屏蔽进度 JSON 后的错误状态及解除屏蔽后的恢复也通过。

独立最终分支评审为 0 Critical / 0 Important，两个非阻塞边界已记录：环境变量资源根先解析真实路径，显式参数额外拒绝根路径重定向；独立 export 中断可能留下无清单目录，读取器拒绝，重试使用新输出目录。两条资源入口仍校验固定散列并隔离实际输出；常规准备及还原缓存采用验证后的文件发布。

本轮已实装验收的同一签名 APK 另保存为维护者本机 `dist/starfall-standalone-home.apk`，大小和 SHA 与上表一致；没有创建 APK Release 或把生成 APK 提交 Git。
