# 生成旧离线客户端的本地演示档

演示档提供一个合成玩家、两张成员卡、第一章第二节点、初始编队和少量本地资源。原协议从冻结描述符生成，卡牌等级、觉醒、时装和技能来自同版原配置。首次由旧客户端 `OfflineArchive` 建立 `archive` 槽，主页可显示昵称“本地演示档”。生成过程只需要本地工具、冻结配置和公开协议描述符。

## 生成种子

准备 `134405862109014364` 的冻结资源，按上级复现入口生成 `outputs/game-source-134405` 下的宿主 Lua 源文件。使用 Python 安装复现依赖中的 `protobuf`，并准备 Lua 5.4。以下 PowerShell 命令从归档 `source` 目录执行。将前两条路径设置为自己的准备产物和 Lua 可执行文件。

```powershell
$prepared = 'D:/fallstar-reproduction/outputs/game-source-134405'
$lua54 = 'D:/tools/lua54.exe'
$demo = 'D:/fallstar-demo/StarfallOffline/archive'
python -B -m tools.public_demo_seed --schema ../reproduction/protocol/descriptor.json --config $prepared --lua $lua54 --output $demo
```

显式 `--lua` 可省略。默认使用 `LUA54`，然后查找 `lua5.4` 或 `lua54`。使用一个全新的演示目录，`--output` 必须以 `StarfallOffline/archive` 结尾。已有同名目录即使为空也会拒绝生成。已有主档、备份和临时档均保留。生成器校验描述符散列并完成配置读取、关系校验和编码后才创建目标。成功以 `manifest.json` 写完和命令退出为准。

将该目录连同旧工程其他安装材料，按照 [旧接入前置与存档契约](../outputs/codex-final-install-contracts.md) 用于全新的演示环境。旧 `OfflineBootstrap` 只在名为 `archive` 的槽启用归档入口，使用旁槽会走研究档分支。首次启动由原存档代码创建 `profile.json`。生成阶段只创建七份响应体与清单。清单记载资源版本、原 schema 和描述符散列、消息类型、各响应 SHA-256，以及 `source=synthetic_public_demo` 和 `localSimulation=true`。夹具标签由清单及可见昵称保留，冻结 `OfflineArchive` 仍按原逻辑读取 protobuf。

## 种子内容

| 响应 | 演示内容 |
| --- | --- |
| `EnterGameRsp` | 具备固定 int64 UIN 的一级本地演示玩家。 |
| `GetSceneInfoRsp` | 第一章 `50000101`，当前关卡 `50110102`，`50110101` 作为合成前置节点。 |
| `GetSceneInfoHomeRsp` | 同一主线数据和锁定的塔场景，文件内容使用 `GetSceneInfoRsp` schema。 |
| `GetChapterStageRsp` | 与主线同源的第一章数据。 |
| `GetAllCardsRsp` | `10000117`、`10000227` 的默认时装 `12001171`、`12002271`，三项原配置技能从一级开始，实例 UID 为独立 int64。 |
| `GetItemsRsp` | 合成初始赠予为体力 100、金币 10,000、角色经验材料 50。对应物品 ID 为 `21000004`、`21000003`、`21010001`。 |
| `GetCardAllTeamRsp` | 第一编队初始放入 `10000117`，保留第二名成员用于复验原 UI 编队。 |

`tools/public_demo_config.lua` 调用冻结 `CardData.CalculatorCardAttr` 得到 43 项属性，再沿用 `OfflineGrowth` 的 `BaseAttribute` 权重算法计算卡牌战力。冻结配置实测如下。

| 卡牌 | 最大生命 | 攻击 | 战力 |
| --- | ---: | ---: | ---: |
| `10000117` | 1,486 | 120 | 1,061 |
| `10000227` | 1,511 | 122 | 1,072 |

种子中的前置进度、物品数量是演示起点，清单有对应来源。新的升级、奖励、商店、战斗通过现有本地事务和配表处理。起始数据没有写入交易回执、战报、抽卡历史或活动已领奖状态。演示档未包含旧个人研究档中的章节、稀有物资或历史活动进度。

实际生成读取 `Util.lua`、`Proto.lua`、`TableData.lua`、`CardData.lua`、`Json.lua`，及 `BaseAttribute`、`BaseCard`、`BaseCardLevelUp`、`BaseCardQualityUp`、`BaseChapter`、`BaseFashion`、`BaseFixed`、`BaseItem`、`BaseSkill`、`BaseSkillLevelUp`、`BaseStage` 的同名 `.lua` 模块。宿主集成测试另读取原 `Protoc.lua`，与 `Proto.Schema` 一起供已有宿主 protobuf 编解码器使用。

## 验证

```powershell
$env:STARFALL_DEMO_CONFIG = $prepared
$env:LUA54 = $lua54
python -B -m pytest -q -p no:cacheprovider tests/test_public_demo_seed.py
```

在复现工具复制后的独立工作目录运行测试时，由工具设置 `STARFALL_REPRO_SUPPORT` 指向复制好的 `reproduction` 目录。分支内直接运行测试会查找相邻的 `reproduction`。未指定 `STARFALL_DEMO_CONFIG` 时，测试使用当前项目 `outputs/game-source-134405`。

- RED 于实现前执行，6 项失败、4 项在准备种子处失败，均指向 `No module named tools.public_demo_seed`。
- GREEN 在 Windows Lua 5.4.8 与本地冻结原 Lua 上执行，最终为 `11 passed in 2.42s`。独立 Python 描述符解码验证七种响应、64 位身份、卡牌配表及属性、章节和编队一致性、重复生成逐字节相同及拒绝既有档、错描述符和坏配置。
- 宿主消费测试用原 `Proto.Schema` 和原 `Protoc.lua` 配置已有二进制宿主 codec，并将生成的 `.pb` 文件交给旧工程 `OfflineArchive.new()` 与 `seed_profile()`。它确认旧归档条件成立、主页场景和卡牌/编队入档、修改后再次应用种子保留本地值。

此轮通过宿主编码和原归档模块的消费验证。原 APK 的 native protobuf、原主页与成员界面、真实编队/战斗和设备冷启仍需在单独的演示槽复验。其他历史功能及未完成候选沿用各自验收记录。
