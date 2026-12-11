# 构建星落单机版 APK

在 `starfall-single-apk` 仓库根目录使用 Python 3.11 或更新版本。构建器从固定本地输入读取资源，并生成 unsigned APK、安装清单和构建明细。

| 输入 | 路径 | 固定值 |
| --- | --- | --- |
| 官方 APK | `../starfall-offline/resources/clients/mumu-official-2.0.0-build23.apk` | 1,703,386,193 字节，SHA-256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad` |
| 暂存资源 | `../starfall-offline/build/device-staging-cdn/staging-manifest.json` | 资源版本 `134405862109014364`，PlayerAssets 11 项共 1,588,042,570 字节，Bundles 7,528 项共 2,491,789,177 字节 |
| 离线替换 bundle | `../starfall-offline/outputs/offline-original-format/a3823a6ad7a5012068c80df2e86ebe11.bundle` | 7,897,630 字节，构建时以实际文件计算 SHA-256 |
| Android 宿主 | `.local/host/classes.dex` | 由 `python tools/build_host.py` 生成，追加为 `classes7.dex` |
| 单机初始存档 | `config/local-seed.json` | 内置身份 `standalone-local`，UIN `10001` |
| 启动脚本 | `runtime/entry.lua` 和三个 `runtime/Standalone*.lua` | 遵循 [运行合同](../config/runtime-contract.json) |

只生成计划和清单时运行以下命令。它会读取并验证实际文件，计算将要写入 APK 的每一项和 unsigned ZIP32 大小。

```powershell
python tools/build.py --plan-only
```

生成候选 APK 时运行以下命令。需要给目标卷预留约 4.2 GB 临时文件空间。如已有同名 APK，还需要保留旧文件的空间。构建器先检查各输出路径的父目录，把三个产物分别写到目标同一卷的临时位置，全部准备就绪后最后替换 APK。

```powershell
python tools/build.py
```

默认产物为 `.local/build/starfall-standalone-unsigned.apk`、`.local/build/manifest.json` 和 `.local/build/inventory.json`。可以分别用 `--output`、`--manifest` 和 `--inventory` 指定输出路径。APK 进入签名流程前需要对齐，签名后仍须复核 classic ZIP32 大小上限，构建明细中的 `estimatedHeadroomBytes` 表示 unsigned 阶段剩余的字节数。

APK 使用独立包名 `dev.fallstar.standalone`、标签 `星落·单机版`、`BootActivity` 和 `StandaloneApplication`。构建器同步修正资源表包名，保留原生库、原绝对类名和原六个 DEX，移除 `android.permission.INTERNET` 和 `android.permission.READ_PHONE_STATE`，并将 `playerassets.json` 的 `updatable` 写为 `false`。`assets/pnsdk/config.json` 中顶层 `term_method` 改为 SDK 支持的 `none`，其余字节照原文件保留。原 PlayerAssets 保留在原位置一次，原 PlayerAssets 和暂存 Bundles 的两个 `versions.json` 都保留输入字节。

`manifest.json` 与 APK 中的 `assets/offline/manifest.json` 字节相同。它列出 Bundles 和四个 Lua 文件的 APK 路径、安装路径、字节数和 SHA-256。`releaseId` 是资源版本和按安装路径排序的文件条目经规范化 JSON 编码后的 SHA-256。安装器据此校验和恢复资源准备。

`inventory.json` 记录实际输入的来源标识和散列、全部暂存条目的去向、全部 APK 条目的尺寸和 CRC、变更条目的 SHA-256，以及 ZIP32 计划尺寸。完整构建还记录 unsigned APK 的实际字节数。构建器按暂存清单中的相对路径读取，校验每个条目的字节数和 MD5，并以实际替换 bundle 的字节生成安装清单。APK 的验证和复制前后会检查同一源文件的标识、尺寸和时间戳。计划和构建明细只使用来源文件名或项目相对路径。

用小型真实 ZIP 验证清单、身份、原压缩载荷、输入拒绝和输出尺寸。

```powershell
python -m pytest -q tests/test_build_inventory.py tests/test_package_apk.py
```
