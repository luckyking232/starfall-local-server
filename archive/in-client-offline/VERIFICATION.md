# 完整开源复现验证

日期：2026-12-11。完整源码、测试、原料准备、构建和设备材料已在独立目录复现。本次没有新增原 UI、首次无 root 导入或无外网冷启动验收，完整游戏仍有未实现、缺证暂挂和未验收的分支。

## 固定代码与输入

完整流水线从提交 `1d8fdab15d88d256fb654332e314b9a050128881` 用 `git clone --no-hardlinks` 新建克隆，先验证公开清单的 452 个 Git 文件，再创建全新的、名称含空格的工作根。只读取按哈希校验的原始官方 APK、CDN 和 Google SDK ZIP 缓存，没有借用旧工程的派生模块、反编译代码、个人归档或构建结果。

随后提交 `2e1df16730c18ec5f0f5b0bf50e444f9df8c61a0` 只修复私档导入和 Windows 不支持硬链接的异常路径及说明。其 `source`、竞技 overlay、世界 BOSS overlay 与完整流水线提交逐字节相同；当时 `source` 的 Git tree 均为 `e6c9c201d8bbdb1e571b4aea565bb32c3527f22f`。该入口又只读复验了同一份完整设备材料，全部通过。后续 CI 的 SDK 解包适配单独记录如下；原游戏 Lua、Java、宿主测试和两个 overlay 保持完整流水线时的字节。

固定输入为原 APK `2.0.0/build23`、SHA-256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`，及快照 `134405862109014364` 的 13,058 个包、3,670,234,339B。公开版本文件和小 bundle 曾由官方 CDN 实际返回 HTTP200，MuMu 官方入口返回的 APK 长度为 1,703,386,193B；入口仍对获取的每个输入重新校验，不把网络可达当作版本正确。

环境为 Windows x64、按两份哈希锁安装的 Python 虚拟环境、Lua/luac 5.4.8、JDK 17.0.18、Git for Windows Bash、固定 Android 35 SDK 和 llvm-mingw。版本、下载地址及完整命令见 [IMPLEMENTATION.md](reproduction/IMPLEMENTATION.md) 和 [toolchain.json](reproduction/toolchain.json)。

## 根独立执行结果

| 检查 | 实际结果 |
| --- | --- |
| `prepare --offline` | 退出 0，377.14 秒；14,600 份规范化字节码、14,560 份反编译源码；341 份原物理模块、19,438,731B；schema/descriptor 与公开原接口逐字节一致 |
| `test-host` | **447 通过，0 失败，0 错误，0 跳过**；pytest 203.29 秒，命令总耗时 206.00 秒 |
| `build-bridge --offline` | 退出 0，8.89 秒；签名、534B 版本资产和本地 TLS 资产校验通过；根又独立用 `apksigner` 验签 |
| `python -m tools.public_demo_seed` | 退出 0，1.46 秒；7 个真实 schema 响应，16 模块配置锁和独立合成身份 |
| `stage-device-payload --offline --revision 1d8fdab… --seed-dir …` | 退出 0，144.32 秒；原底料 7,539 件、4,079,831,747B；复合材料 7,935 件 |
| `verify-device-payload` | 首次 7,935 件 SHA-256 全通过，34.18 秒；最终 `2e1df167` 入口再次全通过，33.14 秒 |
| 复现入口回归 | `2e1df167` 时 **57 通过**，根独立 44.19 秒；加入空环境 SDK 回归后 **60 通过，0 失败，0 跳过**，根独立 39.69 秒 |
| 合成示例专项 | 根独立 **19 通过**；执行原 protobuf/旧实际归档消费者，验证完整属性、原子发布和确切 int64 |
| 根独立服务端 `python -W error tools/check.py` | **59 通过**；根服务端运行源码未改，结果与旧游戏验收分开 |

公开的[机器摘要](evidence/cleanroom-verification.json)保存精确提交、耗时、哈希和分层计数；[JUnit](evidence/cleanroom-host.xml)保存 447 个实际测试结果，只将主机名替换为 `cleanroom`、绝对工作路径替换为 `[work]`。本地构建伴侣 SHA-256 为 `d5b8c2e08f147f27a70d13573644ac9b87a2b72f3bf974b11a69e58817addf38`。它含本地生成的 TLS 私钥，仓库和 CI 不上传此 APK，开发者按同一配方生成自己的密钥与构建。

反编译仍有 **40 个原 `*ByName.lua` 失败**，逐项记入工作根的 `build/repro-unluac.tsv`。它们没有被记成成功或测试跳过；模块准备与宿主测试是不同检查。

## 完整性与独立审查

旧基线的 256 个 tracked 项中，254 个完整纳入。两个不直接公开的文件分别为私有 TLS 库和原版本资产：前者本地生成，后者从冻结公开索引重建并核对固定 534B 哈希。72 个旧提交的来源索引保留，原 Git 对象因包含历史私钥不上传。

竞技候选以完整 overlay 加原 patch 保留，世界 BOSS 的 12 个冻结文件同样完整公开。自有研究与验收代码按 [research/INDEX.json](research/INDEX.json) 和选择说明保留，原游戏派生模块、个人样本和可重建生成物不冒充自有源码。每项公开文件的原始/公开哈希见 [SNAPSHOT.json](SNAPSHOT.json)；默认准备按 [SOURCE_MANIFEST.json](SOURCE_MANIFEST.json) 白名单读取。

合成示例复审在 `6d1e7de` 为 Approved；复现入口两轮修复后在 `2e1df167` 为 Approved，无未关闭项。最终交接审查另核源码完整性、历史来源、清单、许可和公开内容边界，概要见 [REVIEWS.md](reproduction/REVIEWS.md)。原项目和竞技候选 HEAD、12 个世界 BOSS 原文件的哈希均保持不变。

## 尚未新增验收的范围

- `arena-candidate`、`world-boss-wip` 可独立物化，覆盖源码已核对；本次 447 项是 `baseline`，没有将两个变体的全量宿主或原机结果并入。
- 新合成示例的原界面、首次无 root 导入、无主机/无额外 CA/无网络冷启动、多存档最终安装链仍需设备实测。本次未启动 ADB、未改游戏安装、未使用官方账号。
- 完整七阶段游戏尚未全部完成，缺原规则的分支继续暂挂。历史 UI 证据仍以各报告当时的提交、档位和条件为准。
- 公会、竞技、世界 BOSS 只按各自明确状态描述本地模拟；真实支付、真人联机和真实排行榜没有作为完成项。

## 首次公开 CI 发现的 SDK 环境差异

匿名克隆公开提交 `54b255a` 时禁用了系统及全局 Git 凭据，643 份清单文件均按长度和 SHA-256 通过。首次桥接 CI 的 Windows Git 2.56.1 环境缺少 `unzip`：诊断实际输出 MINGW 和 `/usr/bin/cygpath` 后，`command -v unzip` 返回 1。原本机 Git 2.55 包含该工具，所以首次本地构建没有覆盖这个差异。

修复让 SDK 脚本使用入口已经选定的固定 JDK `jar`，移除未声明的 `unzip` 依赖，保留原输入哈希、目录布局和复用规则。真实无 `unzip` 的受限 Bash 下，专项先得到 2 失败/1 通过，再得到 3 通过；根独立全部入口 60 项通过。另在全新含空格的工作根，用相同只读 SDK ZIP 缓存离线构建成功，两个原缓存的哈希保持不变，解包的 Build Tools 169 项和平台 11,162 项逐字节相同。新伴侣独立签名，SHA-256 为 `a3f24ef4c56379b7b3ec274c1e5968472fb0890d22f83da7e7649edc558c9e67`。

这项修复仅改变 SDK 准备脚本、入口的工具探针/传递和专项回归。447 项完整宿主、原模块及复合设备材料的业务源码保持原版本，不重复归算为新设备实测。独立分支的 CI 从公开输入构建桥接并只上传校验元数据；远端执行结果以该分支的 GitHub Actions 为准。
