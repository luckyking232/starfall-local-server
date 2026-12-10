# 参与开发

请先读 [设计边界](docs/design.md)、[接口契约](docs/contracts/runtime.md) 和 [当前进度](progress/features.json)。首期代码是后续产品的共同基础，原游戏接入另有 ACCESS-01 验收门槛。

## 开始一个任务

1. 在 Issues 中查看已有编号；有负责人时先在原任务下协调，避免重复实施。未有任务时使用“功能认领”模板，写明玩家目标、模块、依赖和验收场景。
2. 从最新 `test` 创建 `feature/<任务>` 或 `fix/<问题>`。不直接向 `test`、`main` 推送实现。
3. 每个任务指定文件或领域负责范围。修改协议字段、持久化schema、事务边界或平台接口前，先更新契约并列出所有消费者。
4. 用合成数据添加能证明缺口的失败测试，再实现；不要上传个人账号、raw captures、Token、原游戏客户端或资源。
5. 跑本地检查和对应 Android/协议测试，更新任务证据与进度。PR 的默认目标是 `test`。

```bash
git switch test
git pull --ff-only
git switch -c feature/my-task
python tools/check.py
```

## 合入与晋级

- 功能 PR → `test`，必须通过 **Foundation checks**。该汇总门禁依赖 Python 3.11/3.13、Android 构建与运行、进度页校验及分支策略。
- `test` 验证后，以 `test` 为来源向 `main` 提晋级 PR。CI 拒绝其他来源直接进入 `main`。
- 正式 Pages 只在 `main` 推送且全部检查通过后部署；功能分支和 `test` 保留预览产物及开发 APK。
- 已启用 PR/检查门禁。初期仅有已确认的维护者，外部强制审批人数为0；团队成员明确后由维护者设置至少一名审阅者。内部独立审查结论仍应保留。
- 不强推、不删除长期分支，不借管理员身份跳过未通过的检查。`main` 允许保留晋级合并历史；功能 PR 可 squash。

## 怎样算完成

业务任务须说明：正常入口、输入与前置状态、原版/合成规则来源、成功与失败变更、事务/重试、通知与缓存消费者、停止/重启/切槽结果，以及未覆盖分支。测试、构建、模拟器、原游戏UI和最终交付各自标明范围。

“原游戏可离线”必须有未修改客户端的完整启动、官方网络不可用、实际业务操作和重启证据。基础 Demo、成功回包或能打开原 App 均不满足 ACCESS-01。

## 模块职责

| 领域 | 位置 | 与他人协作的边界 |
| --- | --- | --- |
| 帧与Protobuf | `core/starfall_server/protocol` | 固定消息ID、字段、限长、未知字段与兼容策略；同时更新合成golden |
| 会话与网络 | `gateway.py`、`client.py` | 连接生命周期和有序派发，不计算养成规则 |
| 应用与事务 | `application.py`、`persistence.py` | 核心维护者统一协调共享事务、schema和幂等身份 |
| 玩法规则 | `domains/`、`rules/` | 新领域在自己的目录开发，经应用层协调库存和进度；保留版本化规则来源 |
| Android | `android/`、`android_bridge.py` | 只调用共享核心平台接口；不复制Python业务或接入游戏进程 |
| 公开进度 | `progress/`、`site/` | 记录任务/PR/证据，不能用RPC数量生成游戏完成百分比 |

首批待认领的游戏系统和接入研究列在进度页。尚未确认协作者GitHub账号前，不自动授予权限或给他人分派任务。
