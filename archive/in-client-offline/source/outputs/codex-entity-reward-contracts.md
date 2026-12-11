# 角色、徽章与时装奖励的客户端契约

核查范围为 134405 客户端、随包配置、协议和当前离线补丁。`OfflineBag` 已能解析自选与固定礼包的配置，但在奖励类型大于 1 时返回未接入。`DropTuple` 的 `item`、`changeItem`、`isNew` 用于结果展示。持有状态由角色、徽章和时装各自的消费者同步。以下结论来自静态核查。 [OfflineBag 实体分支](../patches/lua/OfflineBag.lua#L69) · [ItemTuple / DropTuple](../build/protocol-current.proto#L3873)

## Tuple 2 角色

### 已证

- **完整新卡。** `OfflineGacha.createCard` 已实现 `CardInfo`。以专用 `cardUid`、当前 `uin`、配置 `cardId` 建档，`level/quality/grade` 取 `BaseCard`，`exp=0`，正数 `normal_skill/special_skill/burst_skill` 各记 1 级，`gradeUpSkills` 空。`attributes` 用原 `CardData.CalculatorCardAttr` 计算基础属性，`power = floor(Σ属性值×BaseAttribute.power / 10000)`。`fashionId` 为配置默认时装，`ownFashionIds` 记录默认时装的获得时间，角色和全局时装各自入档。`wearBadgeUids`、`badgeSuitIds`、`badgeAttributes`、`badgeId2Levels` 为空，`focus/handBookReward=false`。星级来自 `BaseCard`。`21090005` 的原始选项 2 为 `10000117`，其本地初态为等级 1、突破 0、觉醒 0、默认时装 `12001171`，三项初始技能为 `41011117/41012117/41013117`。 [OfflineGacha 构造](../patches/lua/OfflineGacha.lua#L819) · [选项配置](game-source-134405/BaseItem.lua#L5805) · [角色配置](game-source-134405/BaseCard.lua#L2088)
- **同会话可见。** 新卡奖励条目为 `{item={tupleType=2,itemId=cardId,count=1,uid=cardUid},changeItem={},isNew=true}`。卡档更新 `cardsDirty/cardSyncKey`，`GetAllCardsRsp` 供重登读取。原 `CardUpdateNotify.addCardList` 交完整 `CardInfo`，同时携带 `delCardUidList` 和 `syncKey`。`ActorService` 以 UID 写入缓存，广播 `E_MSG_CARD_CHANGE` 并更新红点。`OfflineBootstrap.syncNewGachaCards` 已在 `DoGachaReq` 结算后的回包构造中分发该通知，扫描的是 `response.drops`。礼包回调消费的是 `response.items`，需共用通知能力。 [角色全量与通知](../build/protocol-current.proto#L1727) · [原角色通知消费](game-source-134405/ActorService.lua#L319) · [离线通知](../patches/lua/OfflineBootstrap.lua#L629)
- **重复边界。** 原自选卡确认文案先查已拥有卡的 `grade >= grade_max`，其次在有 `convert_item` 时查 `ActorData.GetItemCount(convert_item) >= grade_max`。两条各自选 `change_item_full`，其余走 `change_item`。持有量是同 `itemId` 的库存堆求和，等于阈值即进入满额分支。该公式以完整 `grade_max` 比较，觉醒和持有量分别比较。以 `10000117` 为例，满觉醒阈值为 5。觉醒 4、转换物品 `21070117` 持有 4 时预览 `21070117×1` 和 `21000202×12`。觉醒 5 或持有 5 时预览 `21000202×28`。现有 `OfflineGacha.grantDrop` 仅判断觉醒。其重复结果复用原 `cardUid`，`isNew=false`，实际转换物入库存并逐项填 `changeItem`。 [原预览分支](game-source-134405/ItemTipsWindow.lua#L833) · [库存计数](game-source-134405/ActorData.lua#L273) · [转换配置](game-source-134405/BaseCard.lua#L2148) · [离线重复结算](../patches/lua/OfflineGacha.lua#L876)

### 待证

上述完整字段是现有离线新卡初态，原首次发卡服务器的完整载荷与战力还缺独立样本。重复转换两条边界由原自选礼包的客户端预览直接证实，抽卡和其他奖励来源是否使用同一服务器分支，以及一次发多份卡时原服何时计算转换物余额，仍待实测。共用接口可逐份在同一事务视图中结算，使后续条目读到前序结果，并以离线用例固定这一约定。

## Tuple 3 徽章

### 已证

- **独立实例。** 固定箱 `21090055` 的奖励为 `21080231/32/33` 各一枚。每枚需要独立 `badgeUid`，以 `BadgeInfo` 写入 `profile.badges`，读路径已有 `GetAllBadgesRsp.badges/syncKey`。`BadgeInfo` 描述 `uin/badgeUid/badgeId/level/exp`、`mainAttribute/viceAttributes/attributeLevels` 和 `wearCardId/locked/isNew/costGold`，`resetViceAttributeLevels` 用于记录未确认的重构结果。`wearCardId=0` 被原界面用作未穿戴条件。协议将 `wearCardId` 注明为内存字段，卡的 `wearBadgeUids` 表达穿戴关系。领奖回执里 `itemId` 是配置 ID，`uid` 对应实例，提示点击把它传给原徽章详情。`NewBadgeNotify` 带完整实例列表和 `syncKey`，原 `ActorService` 写缓存并广播 `E_MSG_BADGE_UPDATE`。离线发放需接入已有 `badgesDirty/badgeSyncKey` 快照。 [固定箱](game-source-134405/BaseItem.lua#L7229) · [徽章结构](../build/protocol-current.proto#L3951) · [提示点击](game-source-134405/GetItemTipsWindow.lua#L75) · [原徽章通知](game-source-134405/ActorService.lua#L368)

| 固定箱奖项 | 配置固定项 | 主属性配置的 ID 与数值 |
| --- | --- | --- |
| `21080231` | 部位 1，3 星 | `40005401:100`，池中唯一个主属性。 [配置](game-source-134405/BaseBadge.lua#L1313) |
| `21080232` | 部位 2，3 星 | `40005402:50`、`40005403:50`。 [配置](game-source-134405/BaseBadge.lua#L1355) |
| `21080233` | 部位 3，3 星 | `40005404:20`、`40005405:10`、`40005406:20`、`40005407:15`、`40005408:10`、`40005409:15`。这些数值合计 90。 [配置](game-source-134405/BaseBadge.lua#L1398) |

- **可从表算出的值。** 三种配置均有 `vice_initial_num=3`、等级上限 10、成长模型 `40004003`、套装组 `40008003`。副属性候选 `40005501` 至 `40005512` 的配置数值依次为 `100,100,100,100,100,100,60,40,60,40,60,50`。抽中 ID 后，属性的固有基础值、目标属性、增量和显示规则都能查 `BaseBadgeAttribute`。原 `BadgeData.GetAttribute` 按 `value + value_add × 属性等级` 显示，例如 `40005401` 加 `40000103` 平值 `43 + 14×等级`，`40005501` 同属性为 `21 + 17×等级`。徽章配置的固定部位、星级和套装组也可以确定。套装加成按穿戴件数生效。 [属性配置](game-source-134405/BaseBadgeAttribute.lua#L284) · [原属性读法](game-source-134405/BadgeData.lua#L63)

### 待证

表里有 `ID:数值` 候选与初始副属性条数。原服如何解释并归一化这些数值、顺序和是否放回、属性等级与锁定等首次生成值，缺原创建逻辑或同来源回包样本。成长表从等级 0 开始，支持离线零级夹具，但只凭该表无法确定任意礼包的新实例都从 0 开始。现有 `OfflineBadges` 管理已有实例，其确定性升级策略是取第一个未拥有副属性、或提升首条副属性。这套规则无证据可推广到首次生成。允许测试注入合法的完整实例或显式给定属性组合。真实礼包接入前，应取到同来源的 `NewBadgeNotify`，核对载荷，并补够生成策略证据。 [成长第 0 行](game-source-134405/BaseBadgeLevelUp.lua#L98) · [现有等级处理](../patches/lua/OfflineBadges.lua#L404)

## Tuple 4 时装

### 已证

- **全局拥有与单卡拥有。** `profile.ownFashions[fashionId]` 持久保存获得时间。`GetAllCardFashionRsp.ownFashions` 由 `CardService.GetAllCardFashionRsp` 写入 `CardData.SaveFashion` 并更新 `WATCH` 红点。原自选窗口以 `FashionIsContain` 判定已拥有，已拥有选项不可点击，提交时用原始选项索引且数量为 1。角色详情衣柜还读 `CardInfo.ownFashionIds`，角色当前穿着由 `fashionId` 单独表达。`OfflineGrowth.grantFashion` 已有同时存两张拥有表的先例。 [自选时装](game-source-134405/ItemTipsWindow.lua#L872) · [全局消费者](game-source-134405/CardService.lua#L196) · [单卡衣柜](game-source-134405/CardMgr.lua#L153) · [已有离线解锁](../patches/lua/OfflineGrowth.lua#L370)
- **通知和实表例子。** `FashionAddNotify.fashions` 走 `ActorData.SaveSpecialFashion`，消费的是特殊 ID 列表。全局拥有表通过原全量消费者更新。角色已存在时可用完整 `CardInfo` 通知同步单卡拥有表，衣柜若已打开需通过对应的视图刷新入口读取新行。`GetItemTips.Show` 用 `itemId/isNew` 构造时装展示，无实例 UID 消费。未找到 `BaseItem.select_type=3` 或 `BaseItem` 的时装奖励元组。真正的 tuple 4 表项见 `BaseGiftReward[27100001]` 的 `12001183`，对应 `BaseFashion.card_id=10000118`。可用该元组做共用发放的独立测试输入。 [特殊时装通知](game-source-134405/ActorService.lua#L376) · [真实 tuple 4 奖项](game-source-134405/BaseGiftReward.lua#L2) · [时装归属](game-source-134405/BaseFashion.lua#L2656)

### 待证

原固定奖励重复给时装会补偿、忽略还是拒绝，以及尚未拥有对应角色时原服务端如何补齐单卡表，缺同路径回包证据。可在本地先验收有对应卡且尚未持有时装的正例，两个拥有表填同一获得时间并保留既有穿着。补齐已有历史拥有时间、关联后得角色、重复处理及 `uid` 的线上约定分别留待原行为验证。

## 共用奖励接口建议

由调用方在现有结算事务内传入已解析的奖项和事务草稿，例如 `grantRewards(draft, tuples, ctx) → drops, changes`。`ctx` 提供稳定的获得时间和必要的实体生成输入。奖励层只处理实体创建、已有状态判断、重复转换、唯一标识和必要的 dirty/syncKey 更新。返回 `DropTuple[]` 及实际变更的卡、徽章和时装，调用方负责包成本、抽卡历史、事务提交及随后分发的原消息。卡和徽章各自按实例发放。组装响应时按调用方协议选择 `drops` 或 `items`，按照实际变更同步快照和缓存。已落档的回执重放可以补齐缺失缓存，实体 UID、获得时间和转换物以首次事务结果为准。

## 最小后续验收任务

先接通 `21090005` 的第二项 `10000117`，抽出 `OfflineGacha` 的新卡构造和重复转换供抽卡、自选箱共用。用独立测试档核对四种情况：首次获得、觉醒 4 且转换物持有 4、觉醒 4 且转换物跨堆合计 5、觉醒 5 且转换物未满。首次应生成完整卡档，并在 `UseItemRsp` 消费前同步卡缓存和默认时装，重启仍可读取。三条重复场景分别核对具体奖品、`changeItem`、原 `cardUid` 和卡数。用相同 sequence 重放一次，核对无新增卡或重复转化。抽卡新卡和重复分支继续走原抽卡回包与通知。徽章的随机生成和时装的未知业务分支保持各自的取证任务。
