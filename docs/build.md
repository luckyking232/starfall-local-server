# 本地构建星落单机版

第一次参加项目，请先按[新开发者完整流程](developer-guide.md)从工具安装走到设备验收；本文保留构建参数、输入校验和本地签名的技术说明。

在主仓库根目录执行以下步骤。正式入口是 `python -m tools.build_packed`，保留原客户端启动入口和 xasset 资源读取路径。`tools/build.py`、`host/` 和 `native/` 属于 [早期 NativeActivity 试验](research/native-host-contract-v1.json)，相关测试仍保留。

## 1. 准备工具

| 用途 | 工具 |
| --- | --- |
| 准备资源和构建未签名 APK | Git、CPython 3.13（Windows 3.13.5/zlib 1.3.1 与 WSL 3.13.15/zlib 1.3.2 已验证底包重建）、[固定 Python 依赖](../requirements.txt) |
| Lua 源码和原版消费者回归 | Lua 5.4（已验证 5.4.8）。显式设 `STARFALL_LUA`，或在 `PATH` 上提供 `lua5.4`、`lua54`、`lua` |
| 本地签名及完整宿主测试 | JDK 17、Android SDK Build Tools 35.0.0。全量测试另需 Android SDK Platform 35 |
| 历史原生宿主测试 | `PATH` 上的 LLVM `clang`、`ld.lld`、`llvm-readelf`（已验证 Clang 23.1.4） |

Windows PowerShell 可用下列方式选择自己的工具安装。把示例路径换成实际安装位置。SDK 也可由 `ANDROID_HOME` 或 `ANDROID_SDK_ROOT` 指定，JDK 可以直接在 `PATH` 上发现。

```powershell
$env:STARFALL_LUA = 'C:\tools\lua54\lua54.exe'
$env:STARFALL_ANDROID_SDK = 'C:\tools\Android\Sdk'
$env:JAVA_HOME = 'C:\tools\jdk-17'
$env:Path = "$env:JAVA_HOME\bin;C:\tools\llvm\bin;$env:Path"
```

使用独立 Python 虚拟环境。在 Windows PowerShell 运行 `py -3.13 -m venv .venv`，再执行 `.\.venv\Scripts\Activate.ps1`。在 Linux 上运行 `python3.13 -m venv .venv`，再执行 `source .venv/bin/activate`。然后安装依赖。

```sh
python -m pip install -r requirements.txt
```

## 2. 获取和校验固定输入

首次执行 `git clone --recurse-submodules --shallow-submodules https://github.com/luckyking232/starfall-standalone.git` 并进入 `starfall-standalone`。已有源码仓库在切换分支或更新主仓库后同步子模块。

```sh
git submodule update --init --recursive --depth 1
git submodule status resources/game
python -m tools.prepare_resources
```

| 项目 | 位置和校验 |
| --- | --- |
| 固定资源子模块 | `resources/game`，目录化提交 `f96e28b37dc0c2bd95563bde4c46f1ef64e98db6`，主仓库记录当前版本 |
| 原始资源清单 | `resources/game/inventory.json`，schema 2，共 21,665 个输入文件 / 4,351,672,830 字节，SHA-256 `65bd54bf56316b7e4c5e77db271799e6db7a4b3e92aac7cb3263ff1f7f220cf3` |
| 目录化底包 | `resources/game/base/official-build23`，`apk-directory-v1`：1,265 个 APK 文件、12,868 个完整 bundle、两份二进制容器元数据及一份清单，共 14,136 文件 / 1,858,773,668 字节 |
| 冻结增量 | `resources/game/frozen`，版本 `134405862109014364`（`A162.D415.O170.V6`），7,528 个散文件 |
| 还原的官方底包 | `.local/inputs/mumu-official-2.0.0-build23.apk`，1,703,386,193 字节，SHA-256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad` |
| 测试参考 | `.local/reference`，从两份固定原版 bundle 提取 43 个 Lua 消费者与配置，并转换为标准 Lua 5.4 可读的格式以执行宿主回归 |

准备工具验证所有输入、原资源目录映射和容器布局，从真实文件重新生成原压缩流及完整官方 APK，在整包 SHA-256 校验后才原子发布缓存。已有正确底包缓存可以复用，输入仍会校验；缺失、损坏或不兼容的重压缩结果会明确报错。不要用普通 ZIP 工具重新压缩后代替固定底包。格式及验证结果见[目录化接入验收](directory-base-acceptance.md)。

资源按普通 Git 保存，主仓库固定资源提交。新检出用浅子模块，避免下载仍被历史保留的旧 33 段；已有完整资源克隆不会自动缩小。首次检出、构建和签名会同时占用 Git 对象、资源工作树、底包缓存、扩展资源卷和多个约 4.2 GB 的 APK 文件，建议预留 40 GB 以上空间。

环境变量入口先解析资源根的真实路径；显式 `--resource-root` 还会拒绝输入根自身的目录重定向，目录内条目和固定内容在两个入口都受校验。

默认配置可以直接使用。若从其他路径读取同一版本资源，可设 `STARFALL_RESOURCE_ROOT` 供准备与构建共同使用，或分别给准备传 `--resource-root PATH`、给构建传 `--stage-root PATH/frozen`。若准备时另设 `--cache-root PATH`，构建时用 `--source PATH/mumu-official-2.0.0-build23.apk`。解析后的 APK 缓存目录和 `.local/reference` 都须与资源输入目录完全分离，双方均不得包含对方。例如，资源在 `resources/game` 时，`--cache-root ./resources` 会被拒绝。

只研究底包还原时，也可直接调用目录化工具，输出路径须尚不存在：

```sh
python -m tools.apk_directory restore --manifest resources/game/base/official-build23/manifest.json --output .local/directory-study/original.apk
```

日常构建继续使用 `tools.prepare_resources`，由它校验全部固定输入、管理缓存和生成参考。目录里的 APK 文件可以直接查看；固定清单会拒绝未经更新身份的内容改动。

## 3. 运行检查

### 源码检查

GitHub Actions 的 `Source checks` 使用 Python 3.13、Lua 5.4 和小型测试夹具。运行同一批本地测试时可使用尚未初始化子模块的工作树。以下为 Bash 写法，PowerShell 可把参数写在同一行。

```sh
python -m pytest -q -rs --tb=short \
  tests/test_package_apk.py tests/test_resource_chunks.py tests/test_apk_directory.py \
  tests/test_prepare_resources.py tests/test_progress_site.py \
  tests/test_packed_runtime.py tests/test_packed_store.py \
  tests/test_build_packed.py::test_large_offsets_keep_exact_integers_and_the_original_video_entry \
  tests/test_build_packed.py::test_duplicate_packed_key_is_rejected \
  tests/test_build_packed.py::test_append_verifies_unityfs_prefix_and_the_input_digest \
  tests/test_build_packed.py::test_first_entry_is_stored_at_128_and_preserves_original_payloads \
  tests/test_build_packed.py::test_login_stub_stays_in_the_textasset_slot \
  tests/test_build_packed.py::test_packed_cli_keeps_outputs_outside_fixed_resources \
  tests/test_build_packed.py::test_packed_cli_emits_stub_in_output_parent_of_resources
```

### 本地全量测试

资源准备完成后，装齐 Lua、Android SDK、JDK 和 LLVM，再运行全套测试。`-rs` 会列出跳过项及原因，汇报结果时注明。全量测试增加真实冻结资源、原版 Lua 消费者、JVM、原生宿主和 Android 签名对齐夹具等校验。

```sh
python -m pytest -q -rs --tb=short
```

## 4. 本地构建和签名

```sh
python -m tools.compose_packed_runtime
python -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua
```

核心输出为 `.local/packed-build/starfall-packed-unsigned.apk` 和同目录的 `inventory.json`。复现时用相同源码、资源和工具版本构建，核对未签名包清单中的资源卷、APK 条目、原六个 DEX 和 38 个原生库的压缩载荷散列。原官方底包仍在缓存目录。以下用本机开发证书和 Android 工具生成 `dist/starfall-standalone-home.apk`。

PowerShell 示例使用第 1 节配置的 SDK 和 JDK。`keytool` 仅在首次创建开发密钥时运行，交互读取口令。后续本地升级继续使用同一把开发密钥。

```powershell
$buildTools = Join-Path $env:STARFALL_ANDROID_SDK 'build-tools/35.0.0'
$unsigned = '.local/packed-build/starfall-packed-unsigned.apk'
$aligned = '.local/packed-build/starfall-packed-aligned.apk'
$signed = 'dist/starfall-standalone-home.apk'
$key = '.local/keystore/dev.jks'
New-Item -ItemType Directory -Force .local/keystore, dist | Out-Null
if (-not (Test-Path -LiteralPath $key)) {
    keytool -genkeypair -storetype JKS -keystore $key -alias local-dev -keyalg RSA -keysize 2048 -validity 10000
    if ($LASTEXITCODE) { throw 'keytool failed' }
}
& (Join-Path $buildTools 'zipalign.exe') -P 16 -f 4 $unsigned $aligned
if ($LASTEXITCODE) { throw 'zipalign failed' }
& (Join-Path $buildTools 'apksigner.bat') sign --ks $key --ks-key-alias local-dev --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out $signed $aligned
if ($LASTEXITCODE) { throw 'apksigner sign failed' }
& (Join-Path $buildTools 'apksigner.bat') verify --verbose --print-certs $signed
if ($LASTEXITCODE) { throw 'apksigner verify failed' }
& (Join-Path $buildTools 'zipalign.exe') -c -P 16 4 $signed
if ($LASTEXITCODE) { throw 'zipalign verification failed' }
python -m tools.build_packed --verify-apk $signed --runtime-source-file .local/packed-build/standalone.lua
```

在 Linux 上调用 SDK 同目录下的 `zipalign`、`apksigner`，使用同样的参数与顺序。最后一条应显示 `assets/standalone.lua` 仍从 APK 第 128 字节开始且内容匹配。最终 APK 的文件散列随证书和签名工具而变。自己生成的开发证书有独立身份，覆盖升级需要与现有安装使用同一签名。密钥、口令与本地 APK 都留在本机。

签名校验是宿主证据。安装后另行验收独立包名、断网首次准备和冷启、原界面导航实点及存档重启。已有 [MuMu 验收记录](standalone-home-acceptance.md) 标出当时的 APK 散列，`dist` 和 `.local` 下的文件与设备详细证据由维护者本地保存。
