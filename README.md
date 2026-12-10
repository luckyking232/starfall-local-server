# Starfall Local Server · 星落本地服务端

面向多人协作的《星落》体外本地服务端。目标是在手机上额外安装一个独立服务端 App，保留原游戏 App 与资源原样。

基础版本提供共用 Python 业务核心、SQLite 事务存档、原协议子集、Android 宿主、自动构建与公开开发进度。原游戏完全离线冷启动接入单独验收。

本仓为独立新仓，参考上游 [Lhfufu114514/starfall-local-server](https://github.com/Lhfufu114514/starfall-local-server/tree/2e6c246ff7594fbe9f9139d766d8cd62b5df6b08) 的通信研究与已有离线项目的规则研究。来源和复用边界见 [NOTICE](NOTICE)。

- [已确认设计](docs/design.md)
- [实现计划](docs/superpowers/plans/2026-12-11-foundation.md)
- [运行接口契约](docs/contracts/runtime.md)
- [当前状态](STATE.md)
- [开发进度页](https://luckyking232.github.io/starfall-local-server/)
- [构建与 APK](https://github.com/luckyking232/starfall-local-server/actions/workflows/ci.yml)
- [参与开发](CONTRIBUTING.md) · [开发与运行](docs/development.md) · [Android说明](docs/android.md)

## 首次运行

电脑安装Python 3.11+后，在仓库根目录运行，无需游戏资源或个人账号：

```bash
python tools/check.py
python tools/run_server.py --demo
```

Demo经正式的TCP帧、typed Protobuf、应用服务和SQLite路径执行“读角色/背包→升级→再读”。重复运行会继续已有进度，不会重置。规则是明确标注的合成开发规则。

Android开发APK内嵌同一Python核心，支持启停服务和原协议自检。打开App后先启动本地服务，再运行自检；停止并重启后可继续已有状态。原游戏启动按钮使用系统公开入口，ACCESS-01仍待独立验证。下载并安装开发构建的说明见[Android文档](docs/android.md)。

开发流程：`feature/* 或 fix/* → PR → test → 晋级 PR → main`。这次初始提交只建立文档和工程元数据基线，运行功能随后通过功能分支与 CI 进入长期分支。

本仓不包含原游戏客户端、资源包、个人账号回包或凭据。
