# 将材料转入独立演示设备

这份指南对应旧客户端内离线方案。使用全新的演示设备或模拟器安装，不覆盖现有账号或研究档。主机上的准备、构建与复合材料已分开验证；新的合成示例在原 UI 中的首次启动、首次无 root 导入和无外网冷启仍需实测，不能仅凭下面的传输命令判定通过。

先完成 `IMPLEMENTATION.md` 的完整准备、伴侣构建、示例生成和 `stage-device-payload`，并确认 `verify-device-payload` 通过。以下 PowerShell 变量使用自己的路径和 ADB 序列号。

```powershell
$adb = 'C:/Tools/platform-tools/adb.exe'
$serial = '127.0.0.1:16384'
$work = 'E:/work/starfall-repro'
$payload = Join-Path $work 'build/device-payload'
$base = '/sdcard/Android/data/cn.haoplay.game.and.elpis/files'

& $adb -s $serial install -r "$work/resources/clients/mumu-official-2.0.0-build23.apk"
if ($LASTEXITCODE -ne 0) { throw 'Original APK installation failed' }
& $adb -s $serial install -r "$work/companion/build/dev.fallstar.offline.bridge.apk"
if ($LASTEXITCODE -ne 0) { throw 'Local bridge installation failed' }
```

原 APK 不重新签名。伴侣使用本次本地生成的签名；保管自己的签名库，不能把另一位开发者构建的 APK 当作同签名升级。可先尝试一次离线启动，仅确认原 App 是否创建了自己的 `files` 目录，再停止；更新失败据实记录，不为此登录官方账号。停止之后检查目标，下面任何一项不满足都停止转移，保留原目录；不自动清理、root、改 hosts、代理或 CA。

```powershell
& $adb -s $serial shell am force-stop cn.haoplay.game.and.elpis
if ($LASTEXITCODE -ne 0) { throw 'Unable to stop original game' }
& $adb -s $serial shell id
& $adb -s $serial shell "test -d '$base' && test -w '$base'"
if ($LASTEXITCODE -ne 0) { throw 'Device files directory is not ready or writable; preserve the exact failure' }
& $adb -s $serial shell "test ! -e '$base/StarfallOffline/archive' && test ! -e '$base/StarfallOffline/profile-slot.txt'"
if ($LASTEXITCODE -ne 0) { throw 'Existing archive or slot selector: use a separate fresh demonstration installation' }
```

使用普通 `uid=2000(shell)` 检查本轮的设备条件。若 Android 的目录权限阻止 ADB 写入，记录具体版本和失败路径；现有研究中“已布置设备可写”的证据不能替代全新设备权限验收。

对干净且可写的目录，传入的是复合 `files` 层。不要在写好单个逻辑引导覆盖后，又使用原底料修复命令把它恢复为原 bundle。

```powershell
& $adb -s $serial push "$payload/files/." "$base/"
if ($LASTEXITCODE -ne 0) { throw 'Composite payload transfer failed' }

$manifest = Get-Content -LiteralPath "$payload/manifest.json" -Raw | ConvertFrom-Json
$lines = @($manifest.files | ForEach-Object { "$($_.sha256)  $($_.path)" })
$checks = Join-Path $work 'build/device-check.sha256'
[System.IO.File]::WriteAllText($checks, ($lines -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
& $adb -s $serial push $checks "$base/StarfallOffline/device-check.sha256"
if ($LASTEXITCODE -ne 0) { throw 'Unable to transfer checksum list' }
& $adb -s $serial shell "cd '$base' && sha256sum -c StarfallOffline/device-check.sha256" > "$work/build/device-check.log"
if ($LASTEXITCODE -ne 0) { throw 'Device bytes differ from the composite manifest; do not start the game' }
```

最后在伴侣原界面授权 VPN 并使用“启动游戏”。验收记录至少包含：新的游戏进程、实际本地 DNS/SNI/版本请求、原 Home 与“本地演示档”昵称、成员完整属性、原 UI 编队/一次真实战斗及其事务、停止重启后的业务读回。种子不预写这些结果。竞技候选、世界 BOSS 半成品及缺证分支保持各自状态，不由启动进主城推定完成。

已有个人归档的迁移使用独立 `import-existing-archive` 流程，先验证、备份和选择新目录，再按对应旧归档契约导入。本页不提供覆盖现有个人档的快捷命令。
