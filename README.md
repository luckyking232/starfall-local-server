# 《星落》前期离线工程 · 完整开源分支

本分支公开此前客户端内离线工程的完整自有源码、测试、工具和研究成果，并补齐可移植依赖、固定资源准备及合成示例。目标是让其他开发者复现已完成范围，继续开发剩余系统。

- [旧工程源码与各版本](archive/in-client-offline/README.md)
- [复现工具与固定输入](archive/in-client-offline/reproduction/)
- [完整实施计划](docs/superpowers/plans/2026-12-11-full-legacy-source-reproduction.md)
- [实际验证与尚未完成的范围](archive/in-client-offline/VERIFICATION.md)

```powershell
git clone --single-branch --branch archive/legacy-offline-20261211 https://github.com/luckyking232/starfall-local-server.git
cd starfall-local-server
```

然后按[从干净克隆执行](archive/in-client-offline/reproduction/IMPLEMENTATION.md#从干净克隆执行)准备固定输入；测试、构建和材料生成使用同一独立工作根。

## 工程位置

`archive/in-client-offline/source` 是可独立运行测试和构建的旧项目根；`reproduction` 保存固定快照索引、完整协议定义、带许可的工具、宿主辅助代码和准备入口。候选目录与世界 BOSS 目录同时保留完整 overlay 源码及补丁，明确版本和未完成状态。

运行前按复现说明获取固定原 APK、资源与工具链。公开仓库不携带个人账号、回包、存档、密钥或原游戏内容；种子使用独立合成身份，资源由固定公开地址获取并核对哈希。不会要求复制我们的开发机路径或私有夹具。

完整七阶段游戏尚未全部完成。原机已验范围、宿主通过范围、候选与已知失败分别保留，不能因代码公开而称全游戏已完成。

## 仓库主线

当前独立服务端的主线仍在 [main](https://github.com/luckyking232/starfall-local-server/tree/main)，其 [原 README](docs/external-server-main-readme.md)、[设计](docs/design.md)、[贡献流程](CONTRIBUTING.md) 保留。本分支未向 main/test 晋级，旧客户端内入口与当前完全体外服务端架构各自记录。
