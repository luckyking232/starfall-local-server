# 前期原客户端离线工程：源码与复现

本分支完整公开此前的自有离线源码、测试、工具、协议定义、支撑脚本与研究成果。新开发者可以在独立工作目录重建固定输入、运行宿主检查、构建伴侣和生成设备材料，继续开发现有系统。原个人档和私钥没有作为依赖。

当前仓库 `main` 的独立服务端仍按其自身设计推进；这里是前期客户端内离线方案的完整子项目。两条路线和各自的原机验收不能混用。

## 从这里开始

1. 安装 Python 3.13、Lua/luac 5.4.8、JDK 17 和 Git for Windows（含 Git Bash）。准备固定 Windows LLVM 工具用于旧原生实验回归；仅构建伴侣不使用 LLVM。
2. 阅读 [复现实施记录与命令](reproduction/IMPLEMENTATION.md)，安装 `reproduction` 中锁定的 Python 依赖。所有缓存和输出放到新的 `--work` 目录。
3. 使用 `reproduction/reproduce.py` 准备固定 APK、CDN、原模块、测试夹具和工具。可以从公开地址获取，也可以显式使用经过哈希校验的合法本地缓存；不要指向当天新版本。
4. 在独立工作目录运行完整宿主测试、构建伴侣，再按 [合成示例档说明](source/docs/public-demo-seed.md) 生成示例，最后生成复合设备材料。
5. 按 [独立演示设备转移指南](reproduction/DEVICE.md) 检查设备导入前提和已知缺口。工具生成材料，不会自动修改当前游戏安装或覆盖存档。

[本次实际验证](VERIFICATION.md) 记录干净目录、版本、命令和真实结果。历史宿主与原机记录仍保留自己的时间和源码版本，不能当作本次新增验收。

## 三个可开发版本

| 版本 | 完整源码与来源 | 状态 |
| --- | --- | --- |
| `baseline` | [source](source/)，基于 `6f9bb4d700343a020c208ca7493402beece48c61` | 历史已提交工作及公开便携适配；原竞技窗口生命周期有已证失败 |
| `arena-candidate` | baseline 加 [竞技完整 overlay](candidates/arena-native-lifecycle-overlay/) | 原候选 `21210be1d9ea13c7b3594994295ed7cebef1dab9`，宿主曾通过，独立复审/原机完整链仍待验 |
| `world-boss-wip` | baseline 加 [世界 BOSS 完整 overlay](wip/world-boss-overlay/) | 12 个冻结半成品文件，包含已知失败，供继续开发；不声称已完成 |

准备工具按 `--variant` 在新工作根组合源码。原 [.patch](candidates/arena-native-lifecycle.patch) 和 [世界 BOSS 差异](wip/world-boss.patch) 另保留作原始差异参考，它们针对当时上下文；使用可移植版本应选完整 overlay。两个 overlay 有相交文件，不盲目叠加。

## 已公开内容

- `source/patches/lua`：事务存档、角色、编队、养成、主线战斗、任务、经济、探索、霜冻、音乐、历史小游戏、市集、公会/竞技本地模拟等现有实现；没有将空包写成完整功能。
- `source/tests`、`source/companion`、`source/tools`、`source/native`：现有测试、伴侣 Java、资源/发布/归档工具和早期原生实验源码。
- `reproduction`：固定资源索引、完整接口 schema/descriptor、opcode 表、可移植入口、自有宿主辅助代码、带许可的固定 unluac。
- `source/docs`、`source/outputs`：实施计划、原规则缺口、各系统研究、独立复审、原 UI/事务/重启范围。
- [research](research/)：完整分类后的自有研究、验收探针和历史变体，逐项记录来源、别名、生成物排除和旧现场前提；不替代新的标准复现入口。
- [HISTORY.md](HISTORY.md)、[SNAPSHOT.json](SNAPSHOT.json)：旧提交索引和逐文件来源、原始与公开版本散列。旧 Git 对象未直接上传，避免历史私钥进入公开历史。

## 资源与示例数据

固定原 APK 为 `2.0.0/build23`，官方 MuMu 公共入口见 `reproduction/INPUTS.json`。CDN 为 `134405862109014364`，13,058 个包、3,670,234,339B。生成器校验原版本、目录、包长度与哈希，不以当前 CDN 数据混充冻结版本。全部从头获取约需 5.4GB 原始下载，再预留解包、SDK、派生代码和设备材料的空间。

原 APK、AB、解包游戏模块、视频、账号回包/存档、认证文件和密钥不进入 Git。公开完整接口定义与下载索引，执行内容由操作者按固定来源获取。TLS 与伴侣签名密钥在本地生成；升级时保管自己的签名，不使用我们的私钥。许可证和第三方说明见仓库 `LICENSE`、`NOTICE` 及 unluac 自带许可。

公开种子使用独立合成身份与明确的开发初始资源，按原 schema 和配表生成。两名角色由原 `CardData` 计算完整属性；不复制个人研究档，不预写战报或领奖回执。默认示例从第一章开始，旧研究档的稀有物资和活动进度不是交付前提。

## 状态与继续开发

完整七阶段游戏仍未全部完成。[原规则缺口](source/docs/original-rule-gap-register.md) 沿用“缺证暂挂，最后集中核对”。竞技原机全链、世界 BOSS、公会其余路径、其他历史活动、新玩家完整流程、最终无 root 首装/导入等仍有未验收或未实现分支。

在准备好的工作根开发对应领域，新增原配置依据、测试与完整消费者链验证；使用自己的示例档，通过原 UI 实测后再扩大验收范围。不能以 RPC 数量、底座检查或本地模拟冒充完整游戏、真人联机、真实支付或真实排行榜。若将某条规则迁到当前独立服务端，按根目录接口契约和 `PR → test → main` 流程实施。
