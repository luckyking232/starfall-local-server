# 协作工程迁移与复现验收

本文保留 2026-12-11 首次迁移的历史结果。2026-12-12 的底包目录化、当前固定输入和新增设备验收见[目录化接入验收](directory-base-acceptance.md)；当前开发命令以[开发者手册](developer-guide.md)为准。

2026-12-11。本文记录仓库迁移的实际本地验收和 GitHub 远端切换结果。

## GitHub 远端验收

主仓库已从 `luckyking232/starfall-local-server` 改名为 [starfall-standalone](https://github.com/luckyking232/starfall-standalone)，保留仓库 ID、提交历史与历史标签。主仓库和[资源仓库](https://github.com/luckyking232/starfall-standalone-assets)均公开，默认分支为 `main`。

首次迁移提交为 `00270b1cde29290f9b51f7d10c0e59db48192a25`，迁移树为 `a3579ca51efe647a78f57ea79b87987e5836bcb2`。它同时保留六个原远端分支头与单机工程历史。先更新 `test`，托管检查通过后再更新 `main`，两个迁移分支头、文件树及资源子模块相同。

- [test 托管检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48802041394)和 [main 托管检查](https://github.com/luckyking232/starfall-standalone/actions/runs/48802455318)均成功，实际通过 126 项测试及 11 项子测试。
- 两个长期分支均要求 PR、GitHub Actions app 15368 的 `Source checks`、管理员遵守保护及讨论解决，禁止强推和删除。`test` 保留严格同步与线性历史，`main` 允许晋级 Merge 且不要求先回合并目标分支，配置均已通过 API 读回核对。
- 已核对原 SHA 和历史祖先关系后删除 `archive/legacy-offline-20261211`、`docs/foundation-handoff`、`feature/foundation`、`feature/local-update-bootstrap`。远端仅保留 `main`、`test` 长期分支；历史标签 `v0.1.0-foundation` 保留。
- 按用户确认关闭旧 GitHub Pages 展示站，原配置保存在本地备份，仓库 `has_pages=false`。

原仓库完整 Git bundle 的 SHA-256 为 `3af8715b778ab200fd6b36ca98e98287ba00be76a02be4f39a20e92a5d9f5439`，共 16 个 refs，已在隔离裸仓库恢复、核对六个远端头并通过 `git fsck`。旧工程及未提交工作保留。迁移后的功能开发遵循[协作手册](collaboration.md)，本验收记录也通过临时分支 PR → `test` → `main` 发布。

## 固定输入与资源发布

资源仓库：`https://github.com/luckyking232/starfall-standalone-assets`，固定提交 `5e1ef9fff951403e3626267459708f691744530f`。11 个有界普通 Git 批次已经全部上传并逐批核对远端 ref，最终提交通过匿名 Git 请求复核。

- 资源清单包含 7,563 个输入、4,196,290,578 字节；独立审计读取了实际已提交的 Git blob，每个输入的大小和 SHA-256 均匹配。
- 7,528 个增量文件的 MD5 和大小均与原冻结清单匹配。
- 原底包保存为 33 个不超过 50 MiB 的分段。还原后与原文件逐字节一致，大小 1,703,386,193 字节，SHA-256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`。
- 原始参考视频、重复展开的 PlayerAssets、生成 APK 及 LFS 指针均未加入资源仓库。

## 隔离克隆验证

从源码提交 `51350957f772a97c9daaa2de5ddeaba2429feffb` 建立隔离克隆，其父目录不含旧 `starfall-offline` 工程。后续 `086890b` 只修正文档与工作流步骤显示名，没有改动构建代码或测试行为。游戏构建代码基线为 `d80cbeb`。

资源子模块复用了已校验的本地 Git 对象，避免额外下载 4 GB；没有复制原工程的 `.local` 缓存。按照构建手册准备固定资源、还原底包并生成 43 个原版 Lua／配置参考，随后运行完整测试并实际生成 APK。标准 SDK、JDK、Lua 和 LLVM 使用显式配置的本机安装。

该次完整构建前有 197 项测试及 55 项子测试通过。加入 16 项 packed CLI 回归用例后，在隔离克隆的 `675e5a680c8d93b62ca3411f389969f459836458` 复跑全套测试，213 项测试及 55 项子测试通过。两次均有 1 项 Windows 符号链接创建测试因账户权限跳过，同一行为已在 WSL 和 Linux 源码检查中通过。

此前在两份独立工作区生成的未签名 APK 完全一致。新增 packed CLI 校验在写入前检查输出路径，APK 生成逻辑沿用完整构建时的版本。

- 大小：4,194,644,518 字节。
- SHA-256：`3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a`。
- 原扩展资源卷：3,932,557,118 字节，包含 7,523 个追加 bundle。

Android build-tools 35.0.0 执行 `zipalign -p -f 4` 后，工具验证 `assets/standalone.lua` 仍从 APK 第 128 字节开始，长度 29,928 字节。

## 与此前实机验收包的关系

此前 MuMu 验收包的 SHA-256 为 `0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043`；以此散列核对本地旧验收文件后，再逐条读取两个 APK。

新工程对齐后未签名 APK 与该旧签名 APK 的 1,264 个非目录、非签名条目内容逐字节相同，差异数为零。签名与证书由本地签名步骤决定，独立开发者使用不同密钥时不能要求最终签名 APK 的文件散列一致。

此次没有安装新候选或重新运行 MuMu。设备验收继续对应此前的签名包和[原主页验收说明](standalone-home-acceptance.md)，不把本地构建检查写成新增设备实测。

## 源码检查与完整检查

在空资源目录运行 GitHub 工作流的源码检查命令，Linux 通过 126 项测试及 11 项子测试，Windows 通过 125 项测试及 11 项子测试，另有 1 项因符号链接权限跳过。工作流通过 actionlint 1.7.12、三种来源预检场景和文档命令一致性检查。

完整资源回归、实际 APK 构建、设备验收与该源码检查分别记录。[协作手册](collaboration.md)要求维护者核对 `main` 晋级 PR 的实际来源与工作流修改，CI 来源预检只承担相应的辅助检查。
