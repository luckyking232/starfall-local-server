# 协作流程

第一次贡献请按[新开发者完整流程](developer-guide.md)完成环境与基线复现。该流程包含直接协作者、Fork 贡献者的完整命令和 PR 描述示例；本文说明长期分支、资源和功能完成标准。

功能认领使用[开发任务清单](development-tasks.md)，自行登记认领者、子项、依赖 PR 和验收证据。每项的跨系统闭环及完成门槛见[系统验收流程](system-acceptance.md)。

## 分支和提交

1. 同步 `test`，从它创建一个临时分支。以下使用 `origin` 指向主仓库的协作克隆作为示例。Fork 协作者从上游 `test` 创建分支，将分支推到自己的 fork，并把 PR 的目标设为上游 `test`。

   ```sh
   git fetch origin
   git switch --no-track -c feature/member-detail origin/test
   ```

2. 按 [构建手册](build.md) 运行源码检查。改动原版 Lua 消费者、资源、打包或设备行为时，补充对应的全量测试、构建校验或真机／模拟器轨迹。
3. 推送临时分支，向 `test` 发 PR。PR 附检查结果，等 `Source checks` 和评审通过后使用 Squash 合并，以满足 `test` 的线性历史要求。合并后删除临时分支。

   ```sh
   git push -u origin feature/member-detail
   ```

4. 在 `test` 核对需要晋级的源码、资源引用与验证结果，再由同一仓库的 `test` 发 PR 到 `main`。合并前，维护者须在 GitHub 核对 PR 来源确为本仓库的 `test`，审查 PR 对 `.github/workflows/` 的修改，并确认 GitHub Actions 的 `Source checks` 已在该 PR 最新的合并版本上通过。晋级使用 Merge 保留提交关系。`test` 和 `main` 是长期分支。

`Source checks` 在面向 `test`、`main` 的 PR 和两个长期分支的 push 上运行。它使用小型夹具验证 APK 结构、资源准备和 Lua 存档等行为。面向 `main` 的 PR 还有来源预检，随该 PR 的工作流版本运行。全量固定资源、完整 APK 和设备结果由贡献者在本地验证并在 PR 记录。

两个长期分支都要求通过 PR 和 GitHub Actions 的 `Source checks`，管理员同样受分支保护约束。`test` 要求线性历史，合并前功能分支须同步到最新 `test`（`strict: true`）。`main` 允许 Merge 生成合并提交，并关闭要求来源分支先同步目标分支的选项（`strict: false`）。晋级时生成的合并提交留在 `main` 的历史中，`test` 可以保持线性历史并继续发起下一次晋级。

维护者可查阅 [`main` 保护配置](../config/branch-protection-main.json)和 [`test` 保护配置](../config/branch-protection-test.json)。这两份 JSON 对应 GitHub REST 的 [Update branch protection](https://docs.github.com/en/rest/branches/branch-protection#update-branch-protection)。

## 更新资源

`resources/game` 是指向[资源仓库](https://github.com/luckyking232/starfall-standalone-assets)的 Git 子模块。主仓库以 gitlink 固定该目录的提交。底包程序、容器元数据和重建清单在主仓库 `base/official-build23/`，原包资源、展开的 bundle 和冻结增量在资源子模块。保留输入文件的二进制属性，主仓库 `/base/**` 用 `binary -filter` 确保原包内的文本也以原字节入库。更新这些文件时，从 Git blob 逐文件核对大小和 SHA-256。

资源更新先在资源仓库走临时分支 PR → `test` → `main`，再从主仓库引用已经发布且可匿名取得的固定提交。主仓库的同一 PR 更新 gitlink、固定清单身份和涉及的版本／格式校验，记录资源来源和影响，并从固定的两套输入完成准备和相应测试。主仓库同样经临时分支 PR → `test` → `main`。

```sh
git -C resources/game fetch --depth 1 origin REVIEWED_COMMIT
git -C resources/game checkout --detach REVIEWED_COMMIT
git add resources/game
```

将 `REVIEWED_COMMIT` 换成已经发布的资源提交 SHA。

收到已合入的资源更新后，使用 `git submodule update --init --recursive --depth 1` 检出主仓库记录的版本。旧分段和分仓前的完整底包目录仍可从 Git 历史查阅，浅取用于减少新克隆的旧历史流量。当前格式及验收见[底包分仓验收](base-program-migration-acceptance.md)。

提交范围包括可公开的源码、测试夹具、固定程序／资源输入、清单和公开参考链接。签名私钥、口令、真实账号和存档、原始抓包及设备日志、研究录像原文件和生成的 APK 留在本地。PR 中可提供脱敏的复现步骤、日志摘要和产物散列。

## 功能 PR 的完成条件

- 说明入口、实际使用流程、关联界面和原版依据，例如原版配置、消费者逻辑或可定位的录像片段。
- 列出受影响的共享状态、存档字段及由哪些界面读取。验证相关界面即时刷新、导航往返和重启后的状态一致性。
- 验证失败、拒绝或中断后的状态，并记录回归测试和实际操作结果。涉及界面时，检查原公共导航及返回闭环。

以未来的抽卡功能为例，验收应贯穿抽卡结果、卡牌归属写入、成员页刷新、详情可见和重启后持久化，并检查失败后是否保持一致。当前可用范围以 [README](../README.md) 和 [原主页验收](standalone-home-acceptance.md) 为准。
