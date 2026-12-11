# 旧工程复现

复现入口使用 Windows x64、Python 3.13.5、Lua/luac 5.4.8、Git for Windows Bash、JDK 17.0.18 和 llvm-mingw 20261020。下载地址、版本和 SHA-256 见 [toolchain.json](toolchain.json)。Google Android SDK ZIP 按旧工程 [vendor-manifest.json](../source/tools/vendor-manifest.json) 固定，校验后由同一套 JDK 的 `jar` 解包。此次用 Microsoft OpenJDK 17.0.18+8 验证，工具锁另提供同版 Temurin 的官方 ZIP。Linux、macOS 和 WSL 的伴侣构建未验证。

## 从干净克隆执行

从仓库根目录运行以下 PowerShell 命令，将四处工具路径改为本机安装位置。用 `--jdk` 指定 JDK 安装目录，或让同一套 JDK 的四个程序可从 PATH 找到。旧项目的 Git Bash 脚本由复现入口调用。

```powershell
python -m venv .local/legacy-python
$python = (Resolve-Path .local/legacy-python/Scripts/python.exe).Path
$repro = (Resolve-Path archive/in-client-offline/reproduction).Path
& $python -m pip install --require-hashes -r "$repro/build-requirements.lock"
if ($LASTEXITCODE -ne 0) { throw 'Build dependencies failed' }
& $python -m pip install --require-hashes --no-build-isolation -r "$repro/requirements.lock"
if ($LASTEXITCODE -ne 0) { throw 'Host dependencies failed' }

$work = Join-Path (Get-Location) 'build/legacy repro'
$lua = 'C:/Tools/lua-5.4.8_Win64_bin/lua54.exe'
$options = @('--work', $work, '--lua', $lua,
    '--luac', 'C:/Tools/lua-5.4.8_Win64_bin/luac54.exe',
    '--llvm-bin', 'C:/Tools/llvm-mingw-20261020-ucrt-x86_64/bin',
    '--git-bash', 'C:/Program Files/Git/bin/bash.exe')
& $python -X utf8 -B "$repro/reproduce.py" @options prepare
if ($LASTEXITCODE -ne 0) { throw 'Frozen inputs are incomplete' }
& $python -X utf8 -B "$repro/reproduce.py" @options test-host
& $python -X utf8 -B "$repro/reproduce.py" @options build-bridge --offline
```

`prepare` 默认从 [INPUTS.json](INPUTS.json) 锁定的 MuMu 入口获取官方 APK，从固定版本 CDN 取得索引与资源，并下载锁定的 Google SDK ZIP。首次无缓存需要约 5.5 GB 的输入下载。官方资源可用性以实际下载及校验为准。如果保留官方 APK，可加全局参数 `--apk <APK>`。如果已经准备资源，可在 `prepare` 前传 `--cache <resources目录>` 和 `--sdk-cache <Google原始ZIP所在目录>`，并在 `prepare` 后加 `--offline` 禁用下载。缓存中的 APK、版本、目录及每个 bundle 均重新校验。将 APK、缓存和显式指定的工具放在与工作根互不包含的路径。程序将合法输入复制到工作根，输入保持只读。

只开发 Lua、协议和公共示例时运行 `prepare --only modules`，它取冻结版本、四个目录及逻辑、配置原包，完整重建两个 Lua 目录和协议。此模式不需要 APK、Google SDK 或 LLVM，也不能作为全量宿主测试或设备材料准备完成的凭据。初次完整模块处理可能耗时几分钟。原版 `*ByName.lua` 有 40 件无法反编译，逐项记录在 `build/repro-unluac.tsv`。宿主归一化字节码、反编译源码和设备物理模块分别位于 `outputs/game-code-134405`、`outputs/game-source-134405` 和 `build/arena-assets/134405862109014364`。

工作根由入口首次物化，源码可直接在里面修改。默认首次按 [SOURCE_MANIFEST.json](../SOURCE_MANIFEST.json) 逐项校验并复制公开源码。发布清单缺失时，默认初始化会失败。开发者可用全局 `--from-checkout` 在新工作根显式物化当前 checkout 的改动，初始化时排除本地资源、存档和构建目录。选择 `--variant arena-candidate` 或 `--variant world-boss-wip` 时应使用独立工作根，后续每条命令保持同一个 variant。原始差异另以补丁保存，两个覆盖目录的 Python 测试已接入共用的宿主工具路径解析。

## 合成示例和设备材料

在仓库根 PowerShell 中继续执行。设备材料默认从当前公开 Git 提交读取离线 Lua，可用 `--revision <完整SHA>` 指定归档分支的一次提交。要测试工作根里的修改，使用 `--working-source`，复合清单记录工作版模式、实际源路径与 SHA-256，提交字段为空。两种模式均以随设备 Lua 打包的同一份 `OfflineArenaModules.lua` 选择原物理模块。设备暂存以该索引的 SHA-256 区分物理模块缓存。

```powershell
$seed = Join-Path $work 'build/demo/StarfallOffline/archive'
Push-Location $work
try {
    & $python -B -m tools.public_demo_seed --schema "$repro/protocol/descriptor.json" `
      --config 'outputs/game-source-134405' --lua $lua --output $seed
    if ($LASTEXITCODE -ne 0) { throw 'Synthetic seed generation failed' }
} finally {
    Pop-Location
}
& $python -X utf8 -B "$repro/reproduce.py" @options stage-device-payload --offline --seed-dir $seed
if ($LASTEXITCODE -ne 0) { throw 'Device material preparation failed' }
& $python -X utf8 -B "$repro/reproduce.py" @options verify-device-payload
```

`build/device-base` 含原底料和既有的全量 MD5 校验清单。`build/device-payload/files` 对应 Android 包的 files 目录，复合清单将单个 LoginScriptList 引导覆盖、离线 Lua、未插版本字节的原物理模块和可选合成示例逐项固定。要保留多份材料，暂存和校验命令可用同一个 `--output build/<新目录>`。暂存目录须是工作根 `build` 的全新直接子目录，`device-base`、`arena-assets`、`repro-*` 等入口自用路径保留。原始底料二进制在工作根内部优先使用硬链接，文件系统或权限不支持时复制。通过硬链接保存的材料应视为只读，修改前应先复制。引导覆盖、物理模块、来源记录和 JSON 元数据单独复制到每份材料。已有引导覆盖通过长度与 SHA-256 校验后复用，重建时整文件通过校验才替换工作缓存。原物理模块导出器逐字节校验已有目录，首次导出通过临时目录原子发布。

校验入口从归档内的固定索引重算原底料路径、文件数和字节数，核对 APK 身份、引导覆盖、Git 提交（如适用）、Lua 来源和物理模块索引、合成层（如存在）及整个目录的文件 SHA-256。复制一份材料后，可以将 `--work` 指向其父目录、`--output` 指向该材料，使用相同 variant 单独校验。Git 模式需要归档 checkout 包含所记录的提交。校验无需输入缓存、SDK、Lua 或先运行 `prepare`，也不会初始化该目录。过早版本的复合清单缺少来源或签名字段时，使用当前入口重新暂存。旧 `android_resources push` 接收的是原底料清单，再次写原底料会恢复原逻辑 bundle。若手工安装，应按复合清单复核最终路径和哈希，原 App 及伴侣单独安装。首次 VPN 授权、设备目录权限、合成种子进入原界面和断网冷启动须由设备验证。

合成示例是七份软件测试响应，清单须含当前冻结配置锁的 SHA-256。早期未写入锁哈希的示例须重新生成。开发赠予和历史账号数据使用不同来源。可选的 `profiles/local-mail.json` 是单独的开发模拟配置，设备材料不会自动部署这份邮件。拥有合法本地采集归档时，`import-existing-archive --archive <个人采集目录> --output build/private-import/StarfallOffline/archive` 可验证并导出到新目录。可追加明确的 `--home-archive`、`--chapter-archive`、`--extended-archive`、`--shop-archive`，由已有采集校验器先验证每个输入。导入直接使用公开校验器，以只读方式打开输入，仅创建导出所需的路径，无需先运行 `bootstrap`。私档导入允许嵌套输出到 `build`，并拒绝已发布材料、保留目录和输入归档内的路径。伴侣使用本工作根生成的 TLS 和 APK 签名材料，升级需留存自己的签名库。

## 验证记录

- 入口回归 RED 使用 `python -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-red archive/in-client-offline/reproduction/test_reproduce.py`。最初三项在没有入口时失败，设备材料护栏的单测在没有子命令时失败。补齐旧版 envelope 和本地归档导入校验后，`--basetemp=build/repro-import-green` 运行同一测试文件，5 项通过。
- 在独立虚拟环境用两份锁文件安装 Windows x64 包，`pip check` 退出 0。构建 tpk_ar 使用固定的 setuptools 80.9.0 和已核哈希的 10.8 KB 源归档。
- 在含空格的空工作根 `build/portable legacy` 运行上述准备入口，带 `--cache`、`--sdk-cache` 和 `--offline`。校验 13,058 个 bundle 并从两份冻结原包重建 14,600 个宿主输入、14,560 个反编译文件、341 个原设备物理模块（19,438,731 字节）。提取所得 Proto.Schema 与 FileDescriptorProto JSON 均和公开固定文件字节一致。首次验证将 11 个 PlayerAssets 的 APK 提取作为独立命令，现已并入全量 `prepare`。合成基准档 645,702 字节，规模对应旧夹具约 640 KB。真实 `OfflineProfile` 曾因测试档缺失旧版 envelope 而拒绝加载，补齐 schema_version、revision 和存储格式数字键后，实际恢复只用 10,877,000 条 Lua 指令，仍执行原 25,000,000 指令预算和 int64 断言。
- `build-bridge --offline` 在含空格路径实测退出 0。签名已验证且包名为 `dev.fallstar.offline.bridge`，APK SHA-256 为 `bea6739b52b0ef0d508c996f5ca84e6be0d5277af95396554e7cb932d624fc70`，本次本地签名指纹为 `d4e0ec09fedfb698cdb95b568693617846ff490b21f72b3a00b0d4916f811580`。ZIP 内的版本响应和本地 TLS 资产与同一工作根逐字节核对。首轮发现 `javac` 的 @argfile 需要加引号，而 D8 的 @argfile 以整行为路径，保留引号会报 InvalidPathException。两种调用均已按工具语义修正。
- 2026-12-11 10:07（UTC+8）启动全量 `test-host`，使用按哈希安装的 Windows 虚拟环境。`baseline` 和首版合成示例上 439 项通过、0 失败、0 跳过，耗时 199.86 秒。首次早期运行 438 项通过、1 项失败，失败项是合成档 envelope，修复后重跑整套。报告保存在本工作根的 `build/host-tests-bpcs6red/results.xml`。独立验证了 `arena-candidate` 和 `world-boss-wip` 从空根物化，抽查覆盖 Lua 哈希和发布文件一致；两个变体的完整宿主测试留待各自验证。
- 示例从本次反编译所得原始配置生成 7 个响应。`stage-device-payload --working-source --offline --seed-dir <示例目录>` 退出 0，原 APK 签名指纹 `172c81f4945843ef32cec41091b95a8b1d75d02ba8fb67aec912a97a13fea951`，原底料 7,539 件、4,079,831,747 字节。引导覆盖保留原 Bundle 大小，其余 13,718 件 TextAsset 逐项相同。复合材料含 7,935 文件，随后 `verify-device-payload` 逐 SHA-256 再验通过。此轮使用工作根的 Lua，公开提交的固定 Git blob 由发布方独立验证。
- 两项材料回归使用真实文件和清单。RED 在暂存后就地覆写引导、原物理件、来源记录和版本元数据，并模拟重建引导写到一半报错，复现旧文件被重写。修复后，两项回归和原五项入口测试共 7 项通过。`--from-checkout` 仍显式物化当前源码，默认及 `--revision` 仍从指定 Git 对象读取设备 Lua。
- 独立审查修复首轮 RED 使用 `python -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-review-fixes-red archive/in-client-offline/reproduction/test_reproduce.py --tb=short`，使用受控权限运行得到 37 项失败、9 项通过。另用 `--basetemp=build/repro-review-import-output-red` 和 `-k archive_import` 重现私档导出越界，6 项失败、1 项通过。修复后用 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-review-all-final archive/in-client-offline/reproduction/test_reproduce.py --tb=short` 运行完整入口套件，53 项通过，耗时 36.86 秒。两项原有材料不变性回归一并通过。
- 只读复核 `build/portable legacy/build/device-payload` 的 7,935 项历史材料 SHA-256，原清单 SHA-256 保持 `333ec9837a8f5c022496da0bf4432368bc72a5848939b6494ddbce096a035d7f`。从通过固定长度、MD5 与 SHA-256 校验的 APK ZIP 内独立核对 11 项 PlayerAssets，APK 证书仍为 `172c81f4945843ef32cec41091b95a8b1d75d02ba8fb67aec912a97a13fea951`。以 `6d1e7de2b065a0dd74e8bee1cd49a29485c02ae6` 的 Git Lua 索引对现有冻结原包首次导出及复用校验，均得到 341 个原物理模块、19,438,731 字节。用这些底料和含配置锁的合成示例组装独立材料，再执行 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B archive/in-client-offline/reproduction/reproduce.py --work build/repro-review-real-portable verify-device-payload --output payload`，复验 7,935 项 SHA-256，退出 0。该专项复用现有原料，完整干净目录重建另行验证。
- 复审剩余两项用 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-rereview-red archive/in-client-offline/reproduction/test_reproduce.py -k 'keeps_documented_nested or preserves_capture_in_bootstrap or copy_fallback' --tb=short` 重现，4 项失败、1 项通过。失败证据包括 `headless_compat.lua` 名下的合成采集体被引导过程覆写，以及原生 `ctypes.WinError(1)` 和 `ctypes.WinError(50)` 未回退。修复后以 `--basetemp=build/repro-rereview-green` 重跑同一筛选，5 项通过。普通 `EINVAL` 抛出，既有目标仍由独占创建保护。
- 使用复审测试创建的 work 根，再直接调用 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B archive/in-client-offline/reproduction/reproduce.py --work build/repro-rereview-green/test_archive_import_preserves_0/work import-existing-archive --archive build/repro-rereview-green/test_archive_import_preserves_0/work/build/repro-support --output build/private-import-probe/StarfallOffline/archive`。退出 0，三份导出均逐 SHA-256 匹配原采集体。其中 `headless_compat.lua` 的前后 SHA-256 均为 `17bff11f88f4e0d66ed580e847a2b1f3b88da9eb7a0a2df03bd84b8efa7493b6`。
- 受控权限执行 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-rereview-full archive/in-client-offline/reproduction/test_reproduce.py --tb=short`，完整入口回归 57 项通过，0 项跳过，35.15 秒。
- GitHub Windows 镜像的 Git for Windows 2.56.1 诊断输出了 MINGW 和 `/usr/bin/cygpath`，查找 `unzip` 时退出 1。用本机真实 Git Bash 和不含 `unzip` 的受限 PATH 执行 `& 'build/repro-locked-python/Scripts/python.exe' -X utf8 -B -m pytest -q -p no:cacheprovider --basetemp=build/repro-sdk-ci-red archive/in-client-offline/reproduction/test_reproduce.py -k 'without_unzip or wrong_hash_before_extracting' --tb=short`，工具探针和合成 ZIP 解包分别退出 1、127，故意篡改 ZIP 的校验测试通过。修复后用 `--basetemp=build/repro-sdk-ci-green` 重跑同一筛选，3 项通过。以 `--basetemp=build/repro-sdk-ci-full` 运行该文件全部用例，60 项通过，0 项跳过，40.49 秒。
- 本机再用只包含所需 Bash 工具和同一套 JDK 的 PATH，运行 `reproduce.py --work "build/repro SDK CI bridge" --git-bash "C:/Program Files/Git/bin/bash.exe" --jdk "C:/Program Files/Microsoft/jdk-17.0.18.8-hotspot" --sdk-cache "build/portable legacy/tools/vendor/android-sdk/archives" build-bridge --offline`。工作根首次按发布清单物化，读取已有缓存，生成新的本地签名并构建成功。两份输入 ZIP 的 SHA-256 前后一致，实际提取的 Build Tools 169 项与 Android 平台 11,162 项逐字节匹配 ZIP。伴侣包名为 `dev.fallstar.offline.bridge`，APK SHA-256 为 `a3f24ef4c56379b7b3ec274c1e5968472fb0890d22f83da7e7649edc558c9e67`。
- 实机初装、VPN 自检、原 UI 冷启、刚生成的合成种子和历史内置离线功能在当前设备上的交互需要各自的设备证据。本次任务未启动 ADB，未读真实私档。

## 变更文件

- `reproduction/reproduce.py`、`BatchDecompile.java`、`support/extract_protocol.lua`、`toolchain.json`、`requirements.lock`、`build-requirements.lock`、`test_reproduce.py`、本页。
- `source/tests/host_tools.py` 及原先直接使用本机 Lua 路径的 Python 测试。竞技及小游戏回转引用工作根里的固定 JAR/opmap，战斗、霜冻和 AArch64 用例从复现环境解析宿主支持脚本和工具。
- `source/tools/arena_runtime_assets.py` 支持显式传入已取出的索引字节或已解析模块列表，保留旧命令及默认参数行为。
- `source/tests/lua/offline_profile_json_test.lua` 使用合成的同尺度基准档；`source/tests/test_companion_bridge.py` 明确要求 Git for Windows Bash；`source/tools/build-companion.sh` 与 `source/companion/tests/run-host-tests.sh` 适配含空格的 Java 路径参数。
- `candidates/arena-native-lifecycle-overlay/tests/test_offline_arena_lua.py` 和 `wip/world-boss-overlay/tests/test_offline_world_boss_lua.py` 复用相同 Lua 路径解析。源补丁保留原始差异。

以下为 `source/tests` 中改用统一 Lua 路径的确切文件名。另有 `test_offline_runtime.py` 读取显式 LLVM 路径。

```text
test_lua_bundle.py
test_offline_actor_lua.py
test_offline_archive_lua.py
test_offline_arena_lua.py
test_offline_arena_solver_lua.py
test_offline_badges_lua.py
test_offline_bag_lua.py
test_offline_battle_general_lua.py
test_offline_battle_lua.py
test_offline_bootstrap_lua.py
test_offline_dispatch_lua.py
test_offline_energy_lua.py
test_offline_expedition_lua.py
test_offline_exploration_lua.py
test_offline_frost_lua.py
test_offline_gacha_lua.py
test_offline_growth_lua.py
test_offline_guild_lua.py
test_offline_historical_mini2_lua.py
test_offline_loader_lua.py
test_offline_mail_lua.py
test_offline_music_preferences_lua.py
test_offline_profile_json.py
test_offline_profile_lua.py
test_offline_progress_lua.py
test_offline_purchase_lua.py
test_offline_seal_ui_lua.py
test_offline_seals_lua.py
test_offline_shop_lua.py
test_offline_supplies_lua.py
test_offline_tasks_lua.py
test_offline_team_lua.py
test_original_lua_bundle.py
```
