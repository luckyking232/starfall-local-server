# 底包程序与资源分仓验收

2026-12-12。主仓库提供官方底包的程序与容器重建信息，资源子模块提供原包资源和冻结增量。下文列出固定输入、复现命令和验收记录。分仓前 schema 2 版本的实装设备证据及公开标签见[目录化接入验收](directory-base-acceptance.md)。

## 固定输入

| 位置 | 内容与大小 |
| --- | --- |
| `base/official-build23/` | `apk/` 下除 `assets/` 外的原文件、`metadata/` 与原 `manifest.json`。共 850 文件 / 210,027,675 字节，内含 6 个 DEX、38 个原生库 |
| `resources/game/base/official-build23/` | `apk/assets/` 与 `bundles/`，共 13,286 个底包输入 |
| `resources/game/frozen/` | 原冻结增量与暂存清单，版本 `134405862109014364` / `A162.D415.O170.V6` |
| `resources/game/inventory.json` | schema 3，`files` 只列资源侧底包与冻结输入，共 20,815 项 / 4,141,645,155 字节，SHA-256 `8d54314f153d7ab2a4164b4db3cb1c73a2183727db5c480ec8de7618d066e689` |
| `base/official-build23/manifest.json` | 原 `apk-directory-v1` 清单，声明 14,135 个逻辑底包输入。大小 8,777,034 字节，SHA-256 `34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93` |

主仓库锁定子模块提交和两份清单身份，资源清单的 `officialApk.manifestSize` 与 `officialApk.manifestSha256` 也固定主底包清单。`apk/assets/` 与 `bundles/` 只从资源侧读取，其他底包路径只从主清单所在目录读取。目录集合、实际文件散列、冻结输入和原 `PlayerAssets` 映射在复用缓存前验证。主仓库的 `/base/**` 按 `binary -filter` 入库，逐项比较 Git blob 和原始散列，覆盖原文件中的 7 个 CRLF 文件。

## 复现入口

本轮固定源码标签为 `base-split-baseline-2026-12-12`，资源 gitlink 为 `ef06c70aa3fcdee9d0e84160a9c706f00664e723`。隔离复现使用源码 `c435a0522e288778492f59cb5a9cfb50936f6465`；标签在同一实现上补入验收记录和网页构建说明，程序、资源和运行逻辑相同。

在主仓库根目录同步已检出源码所固定的子模块。`git rev-parse HEAD:resources/game` 和子模块的 `HEAD` 应输出同一个 SHA。以下使用[开发者手册](developer-guide.md)创建的 Windows 虚拟环境。

```powershell
git fetch origin tag base-split-baseline-2026-12-12
if ($LASTEXITCODE) { throw 'baseline tag fetch failed' }
git switch --detach base-split-baseline-2026-12-12
if ($LASTEXITCODE) { throw 'baseline checkout failed' }
git submodule update --init --recursive --depth 1
if ($LASTEXITCODE) { throw 'fixed resource checkout failed' }
git rev-parse HEAD:resources/game
git -C resources/game rev-parse HEAD
$python = (Resolve-Path '.venv/Scripts/python.exe').Path
& $python -m tools.prepare_resources
if ($LASTEXITCODE) { throw 'resource preparation failed' }
& $python -m tools.compose_packed_runtime
if ($LASTEXITCODE) { throw 'runtime compose failed' }
& $python -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua
if ($LASTEXITCODE) { throw 'packed build failed' }
Get-FileHash -Algorithm SHA256 '.local/inputs/mumu-official-2.0.0-build23.apk', '.local/packed-build/starfall-packed-unsigned.apk'
```

只还原官方 APK 时，选择尚不存在、且位于两侧固定输入之外的输出文件。正式准备器还会校验资源清单和冻结资源，并生成 43 份 Lua／配置参考。

```powershell
& $python -m tools.apk_directory restore --manifest base/official-build23/manifest.json --asset-root resources/game/base/official-build23 --output .local/restore/original.apk
```

旧分段及分仓前的程序文件保留在普通 Git 历史中。新资源提交先在资源仓库经 PR 合入 `test` 并晋级 `main`，主仓库随后按同样流程发布固定引用。步骤见[协作手册](collaboration.md#更新资源)。

## 产物对照与实际记录

| 迁移前对照产物 | 字节数 | SHA-256 |
| --- | ---: | --- |
| 官方底包 | 1,703,386,193 | `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad` |
| 默认未签名单机 APK | 4,194,644,518 | `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a` |
| 历史签名及 MuMu 实装候选 | 4,194,765,980 | `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043` |

| 验收项 | 记录 |
| --- | --- |
| Git blob 与冻结资源 | 850 个主侧 Git blob 逐项大小、SHA-256 与迁移前原清单和工作树一致，7 个含 CRLF 的文本字节保持。新两侧合并完整覆盖旧 21,665 项；资源的 `apk/assets`、`bundles`、`frozen` 子树均未变化，冻结树为 `28e5940361060a7f91d80ce08edb187cab2eba2e` |
| 从空缓存准备并还原官方 APK | Windows CPython 3.13.5 / zlib 1.3.1，双来源空缓存实际准备通过，生成 43 份参考。原包大小和 SHA-256 与上表一致，204 个 8 MiB 读块逐字节相同，原 APK v1/v2/v3 验签通过 |
| 重新构建默认未签名 APK | 新目录完整 packed 构建通过，4,194,644,518 字节、SHA-256 `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a`。与迁移前整包逐字节相同；原 6 个 DEX 和 38 个原生库的压缩载荷校验通过，Lua 为 29,928 字节、APK byte 128 |
| 完整回归与隔离检出 | 全新隔离源码检出 `c435a05`、资源浅历史 1 条且无 alternates、全新 venv，默认 prepare／43 参考／默认完整 packed 构建均通过；没有借用旧 APK 或参考缓存。最终全量 **426 项通过、55 个子测试通过，2 项 Windows 符号链接权限跳过**；官方底包和未签名 APK 大小及 SHA 与上表一致，Lua byte 128。依赖用本机已缓存轮子安装，资源复用本地已验 Git 对象。独立评审及修复后复审均通过，无未决发现 |
| 资源与源码发布 | 资源经 [PR 1](https://github.com/luckyking232/starfall-standalone-assets/pull/1) → test、[PR 2](https://github.com/luckyking232/starfall-standalone-assets/pull/2) → main `ef06c70aa3fcdee9d0e84160a9c706f00664e723`；源码经 [PR 20](https://github.com/luckyking232/starfall-standalone/pull/20) Squash → test `2d2ca01`、同仓 test [PR 21](https://github.com/luckyking232/starfall-standalone/pull/21) Merge → main `bcba785`。源码两分支与固定标签同树 `3177afac8a948cca438520d566a194effd2e11a4`；两仓固定引用及源码标签均已匿名核验，旧历史保留。资源仓库无托管测试工作流，按文件／子树证据验收；源码 CI 和部署如下 |
| 已签名 APK 与设备 | 本轮使用既有维护证书只读签名到新路径：16 KB 对齐检查、v1/v2/v3 验签通过，4,194,765,980 字节、SHA-256 `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043`。与迁移前签名件 501 个 8 MiB 读块逐字节一致，Lua byte 128。未重做设备操作；该相同产物的历史 MuMu 实装及断网冷启证据见[目录化接入验收](directory-base-acceptance.md) |

生成 APK、签名私钥、原始研究录像与个人设备日志留在本地。

## 发布回执

首次分仓发布的[功能 PR 检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48938742165)、[test 推送检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48938870849)、[main 晋级检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48938898241)与[main 推送检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48939040002)均成功。托管 Linux 检查为 326 项通过、11 个子测试通过，14 项 Windows 专用用例跳过；前文 Windows 全量结果单列。分支保护的 `Source checks` 固定 GitHub Actions app 15368，规则没有改动。

[Pages 首次分仓部署](https://github.com/luckyking232/starfall-standalone/actions/runs/48939123774)成功，公开 8 个静态文件均返回 200，并与相同源码／运行号生成的工件逐字节一致；当时 source SHA 为 `bcba7858f0adf468e15d40c631a2c50642b191ac`。本发布回执只更新文档、网页证据和 STATE，再经正常 PR／CI 晋级。最新网页对应的源码及部署运行可直接读取 [deployment.json](https://luckyking232.github.io/starfall-standalone/deployment.json)。
