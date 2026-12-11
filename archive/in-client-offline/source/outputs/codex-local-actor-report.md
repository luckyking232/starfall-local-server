# 本地账号资料与设置事务

首版提交 `6f7a60d703c751a35a946f1cdf67e36ae7e59d6c`，基线 `35174f184bf9f3d59b8190596d78436504c80e67`。提交内容为事务模块、加载与启动接入、覆盖扫描及对应测试，共 9 个文件。报告和覆盖台账位于 Git 忽略目录。

每个成功请求以 `actor:<request>:<session>:<sequence>` 写入本地槽位。重复修改请求取得首次响应，物品同步重用首次请求键并读取最新库存。非法参数、未拥有的展示项和余额不足会中止存档事务，保留原修订号、资料和资源。引导仅记录客户端已报告的真实步骤。旧账号归档仍提供未变化的原始快照，已写入本地的资料和引导使用对应持久记录。

## 协议和客户端证据

| 操作 | 原始证据与处理 |
| --- | --- |
| 设置 | `protocol-current.proto:610–617,6821–6827` 定义完整 `settings` 字符串与可选 `opType/value`。`ActorService.lua:206–214` 将操作值转为字符串。`PlayerPrefsUtil.lua:151–205` 给出带编号的客户端设置。`SettingUtil.lua:6–18,89–98` 以 JSON 保存整表并逐项恢复。保存时保留原字符串，进入时优先用槽位值，未写过的归档槽位使用归档设置。 |
| 展示卡与物资可见性 | `protocol-current.proto:525–535,562–575` 指定 `displayCards` 与 `hideResource` 位于详情。`ChoiceWindow.lua:56–105` 以 `cardId` 选择最多三张卡。`PlayerWindow.lua:117–138,324–330` 和 `ActorService.lua:187–204` 对应该开关及窗口通知。校验现有卡牌，保留详情中的历史统计和其他属性。 |
| 生日 | `protocol-current.proto:779–785` 与 `ActorService.lua:442–450` 用 `month * 100 + day`，响应携带完整 `ActorInfo`。`BirthdaySettingWindow.lua:6–17` 的二月允许 29 日，`PlayerWindow.lua:38–55` 仅对未设置状态显示入口。 |
| 展示时装 | `protocol-current.proto:1918–1924,3618–3637,3778–3779` 定义最多五个时装 ID 与 `ActorInfo` 响应。`WatchWindow.lua:155–189,212–235,392–417` 使用已装备时装、卡牌所有权和账号持有的特殊时装。按请求顺序保存，缩短列表后仅重置越界的展示位置。 |
| 头像 | `protocol-current.proto:622–636,3641–3648` 区分 `faceId` 与 `ActorHead`。`UIUtil.lua:495–540` 将旧式 `faceId` 作为时装头像回退。`ChoiceHeadWindow.lua:75–101,134–166,391–417,430–508` 与 `CardMgr.lua:125–163` 给出角色头像的默认时装、突破阈值和已持有额外时装，还有背包头像与头像框。`ActorData.lua:320–333` 按物品类型取有库存条目。头像和随请求携带的框重新验证所有权和有效期。合法的已装备框保留有效元数据，失效框随换头像清除。 |
| 引导 | `protocol-current.proto:639–655,4218–4223` 定义请求和持久条目。`GuideMgr.lua:175–205,775–784` 读取 `BaseGuideProcess` 中的普通步骤、重连步骤和关键步骤。`ActorData.lua:100–128` 按引导 ID 合并完成步骤。请求必须匹配 `BaseGuideProcess` 和 `BaseGuideStep`。 |
| 物品同步 | `protocol-current.proto:6424–6433`、`ActorService.lua:155–166` 与 `ActorData.lua:164–191` 定义主动拉取的增量消费。投递时读取当前全部物品、存档中已消失但客户端仍缓存的 UID、首次请求键和当前持久键。同步回执只保存请求键，不储存历史物品快照。 |
| 改名 | `protocol-current.proto:436–442,3632`、`PlayerWindow.lua:258–303`、`RenameWindow.lua:25–47` 及 `Util.lua:181–208` 确定首免、去除半角与全角空格及至少两个 Unicode 字符。原窗口实测输入上限为 8，事务使用相同的字符计数边界。`BaseFixed.lua:20–23` 的 `1:21000001:300` 与 `protocol-current.proto:1999` 指定后续每次扣 300 绑定钻石。余额与名称一同结算，原本已加载的客户端敏感词过滤继续生效。 |

## RED 和 GREEN

普通沙箱首次执行聚焦 pytest 时，系统 Lua 子进程被 `WinError 623` 拒绝。受控重跑同一命令后，8 组账号场景因 `OfflineActor` 无本地实现失败，启动与外部加载断言失败，覆盖测试发现独立 Lua 文件会被旧扫描器误计为已实现。异常类型、稀疏列表及旧档已装备时装的补充用例先复现失败，再修正代码。启动夹具的计数断言改为比对修改前实际计数，因同一夹具此前已执行额外一场战斗。

内存文件系统中运行真实 `OfflineProfile`，覆盖顺序重放、重启、相同序列号跨会话与槽位、失败回滚、64 位卡牌和物品 UID 以及归档属性保留。调用原 `ActorService`、`ActorData` 与 `SettingUtil` 消费回包或读取持久设置。启动测试覆盖归档设置回退、分发表、详情刷新和物品同步正常入口。

- 聚焦账号、启动、加载、覆盖、存档及归档测试 30 项通过，用时 3.22 秒。
- 完整 `python -B -m pytest -q --basetemp build/pytest-local-actor` 测试 194 项通过，用时 69.59 秒。
- `luac54 -p` 检查六个变更的 Lua 文件，`git diff --check HEAD^ HEAD` 检查提交，两项正常退出。

## 路由

`outputs/rpc-coverage.json` 已重算。客户端实际调用的请求 296 个，其中 105 个有本地路由，191 个仍未实现。新增 10 个 `OfflineActor` handler。协议定义总数为 325，另有 29 个未检测到调用的请求，其中 1 个已有本地处理。覆盖扫描要求 Bootstrap 同时创建并合并 `OfflineActor` 的 handler 表。

## 独立评审修正

修正提交 `9b9f6bf0510cc340f6a35d218e05b752e2011203`。修改和测试限定在 6 个账号相关文件。专项 35 项通过，用时 2.94 秒。完整标准测试 199 项通过，用时 66.78 秒。四个变更的 Lua 文件通过 `luac54 -p`，提交通过 `git diff --check HEAD^ HEAD`。覆盖仍为 105/296。三项问题已通过独立复审。

### 物品同步交错投递

测试通过 `OfflineBootstrap` 实际的延迟回调和原版 `ActorService`、`ActorData` 及 `MsgWaiter`。先排队首次同步，再在投递前用真实本地改名事务扣除 300 绑定钻石。RED 时存档与已更新的客户端余额为 40，首次同步回包到达后写回历史余额 340。调整 `GetItemsReq` 和 `SyncItemsReq` 在延迟回调内构造响应并立即投递，余额保持 40，客户端键等于存档键。原 `MsgWaiter.lua:97–110` 已丢弃已消费序列号，重放测试另验证了同步键只写入一次。库存读取结果在每次应答时重建，直接回执重放测试确认响应使用后续数量、物品和同步键。

### 归档重启同步键

用真实 `OfflineArchive` 与内存文件系统上的真实 `OfflineProfile` 重新启动两次。夹具在 protobuf 边界提供原始归档响应与旧键 `418719183602225007`。首次拉取保持归档响应，主动同步持久化新键后重启。RED 时原 `GetItemsReq` 仍返回旧键并覆盖已持久的新键 `3`。修正后优先返回已持久的本地同步键和当前物品，物品数量及所有权标记保留。

### 随请求携带的头像和框

`ChoiceHeadWindow.lua:430–441,469–481` 更换头像或框时会携带已装备的其他字段。RED 时，原来已装备但当前不满足所有权要求的头像可被重新保存，携带的过期框也被保存。修正后重新校验成员头像和物品头像，有效期内且仍拥有的框保留元数据。失效或缺失的旧框在换头像时清除，所选新框仍须有效且实际拥有。`HomeWindow.lua:512–526` 和 `UIUtil.lua:495–507` 说明客户端以无框状态处理失效框，并使用期限控制排名框显示。

## 原改名窗口长度

主代理在隔离槽 `actor-research` 经原 `PlayerWindow` 打开原 `RenameWindow`，只读取得 `uis.Main.Rename1.NameTxt.maxLength` 为 8。设备日志记录 `1796699401 originalRenameMaxLength=8`，同次原窗口截图显示后续改名费用 300。服务端独立长度校验仍缺证据。[设备日志](<WORKSPACE>/starfall-offline/outputs/device-codex-actor-ui-probe.txt:2) · [原窗口截图](<WORKSPACE>/starfall-offline/outputs/device-codex-actor-rename-readonly.png)

RED 时，原事务接受 9 个 ASCII 字符和 9 个汉字，两项边界测试均失败。修正后沿用去除半角、全角空格及 UTF-8 字符计数，接受 2 至 8 个字符。测试验证 9 个字符不会扣款、增加改名次数、写入回执或提高修订号。同一序列号随后提交含空格但规范化后恰好 8 个字符的名称，成功改名并只扣一次配置费用。

提交 `8f54dcd025d91b5b2ad274762b3f72af0ec0c95a` 只涉及账号事务模块和两个测试文件。专项 37 项通过，用时 3.51 秒。完整标准测试 201 项通过，用时 66.39 秒。两个变更 Lua 文件通过 `luac54 -p`，提交通过 `git diff --check HEAD^ HEAD`。

## 仍需现场核实

- 旧 `ChangeFaceReq` 有可靠的字段与显示消费者，旧服务端额外发放头像的私有条件未保留。该请求只承认具备当前本地配置和所有权依据的时装。`ChangeHeadReq` 使用可证实的客户端头像解锁条件，不发放缺乏证据的头像或头像框。
- 本项范围为已有本地槽位的资料事务。`CreateActorReq`、真人好友或资料、真实账号认证及兑换码留给各自后续任务。既有研究档启动引导设置未改。设备实测由主代理负责。
