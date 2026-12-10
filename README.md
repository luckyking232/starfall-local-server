# Starfall Local Server · 星落本地服务端

面向多人协作的《星落》体外本地服务端。目标是在手机上额外安装一个独立服务端 App，保留原游戏 App 与资源原样。

当前正在建设可持续扩展的基础版本：共用 Python 业务核心、SQLite 事务存档、原协议子集、Android 宿主、自动构建与公开开发进度。原游戏完全离线冷启动接入单独验收。

本仓为独立新仓，参考上游 [Lhfufu114514/starfall-local-server](https://github.com/Lhfufu114514/starfall-local-server/tree/2e6c246ff7594fbe9f9139d766d8cd62b5df6b08) 的通信研究与已有离线项目的规则研究。来源和复用边界见 [NOTICE](NOTICE)。

- [已确认设计](docs/design.md)
- [实现计划](docs/superpowers/plans/2026-12-11-foundation.md)
- [运行接口契约](docs/contracts/runtime.md)
- [当前状态](STATE.md)

开发流程：`feature/* 或 fix/* → PR → test → 晋级 PR → main`。这次初始提交只建立文档和工程元数据基线，运行功能随后通过功能分支与 CI 进入长期分支。

本仓不包含原游戏客户端、资源包、个人账号回包或凭据。
