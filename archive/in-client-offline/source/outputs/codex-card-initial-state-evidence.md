# 角色初态的原版证据复核

`BaseCard` 与 134405 原版卡册快照足以推导普通角色的基础成长、初始三项技能、客户端显示所需的属性子集及战力。`21090005` 的首次发卡仍暂挂。现有抓包是持有状态查询，缺同来源首次发卡的结算、通知及默认时装获得时点。已持有角色的单份重复转换有独立的原窗口和配置证据，可单独核对。

## 捕获来源

- `OfflineBootstrap` 以应用持久目录的 `StarfallOffline/archive` 为归档根。`OfflineArchive` 读对应 `.pb`，在首次导入中复制解码卡表，未经过 `OfflineGacha` 新卡构造。归档响应直接取原始消息体。 [根目录](../patches/lua/OfflineBootstrap.lua#L74) · [读取与解码](../patches/lua/OfflineArchive.lua#L63) · [导入卡表](../patches/lua/OfflineArchive.lua#L206)
- 只读核对 `profiles/private/live-*/responses/0002_GetAllCardsReq.{body,msg}.pb` 和 `profiles/private/extended-*/responses/0003_GetAllCardsReq.{body,msg}.pb`。两套原消息体与 envelope 的长度、SHA-256 都符合各自 manifest。envelope 的消息号为 `101401`，序号与 manifest 一致，返回码为 0，正文与 `.body.pb` 逐字节相等。三个 `build/device-offline-seed*` 目录中的 `GetAllCardsRsp.pb` 均与 `live` 捕获逐字节一致。两套快照是同一账号的 41 张卡，各有 18 张 `level=1, quality=0, grade=0` 的记录。这些是同一批角色的两次观察。 [捕获写入契约](../tools/account_archive.py#L353) · [归档校验与选择](../tools/archive_seed.py#L37) · [响应协议](../build/protocol-current.proto#L1732)

## 初态样本及可推导边界

`21090005` 的第 2 项是 `10000117`，第 4 项是 `10000132`。后者在两份捕获中都是 1 级、突破 0、觉醒 0，给出了**同一选项表中角色的原服低等级状态**。快照无获取来源字段。两份捕获中 `10000117` 均已 70 级、突破 1、觉醒 0，不能据此读取它的首次发卡载荷。 [自选箱配置](game-source-134405/BaseItem.lua#L5805) · [10000132 配置](game-source-134405/BaseCard.lua#L4003) · [10000117 配置](game-source-134405/BaseCard.lua#L2088)

| `CardInfo` 字段 | 捕获与配置支持的结论 | 尚待核对 |
| --- | --- | --- |
| `uin/cardUid/cardId` | 两套快照分别有 41 个唯一的 `cardUid`。全部 `uin` 匹配各自 `EnterGameRsp.actor.uin`。`cardId` 由所选 `BaseItem.effect_value` 指定。客户端用 `cardUid` 定位并替换卡行。 | 原服 UID 分配策略无证据。离线可以分配本档唯一且可持久化的整数 UID，这是本地身份方案。 |
| `level/quality/grade/exp` | 配置给出 `10000117` 和 `10000132` 的 `1/0/0`。18 个原服低等级样本均为 `1/0/0`，`exp` 字段未编码，按协议缺省为 0。 | 样本只证实普通低等级卡形状，仍缺该礼包的首次发卡行。 |
| `skill2Level/gradeUpSkills` | 18 个样本的技能表均精确等于配置中的普攻、特殊、爆发三项各 1 级，觉醒技能表为空。`10000132` 为 `41011132/41012132/41013132`。`10000117` 的配置对应 `41011117/41012117/41013117`，是可推导的初始技能集。 | 70 级的 `10000117` 行还有 `41019117` 领袖技能。它只说明后续持有状态，原快照无法给出领袖技能的首次解锁时点。 |
| `attributes/power` | 用冻结表和原基础公式复算后，18 张样本收到的 19 项属性逐键同值。用捕获的属性乘 `BaseAttribute.power`、求和除 10000 向下取整，18 张战力均准确复现。`10000132` 的生命上限 1465、攻击 120、防御 28、战力 1054。`10000117` 按相同初态口径推导为 1486、120、28、1061。 | `10000117` 的这些初始数值是复算结果。首次通知的属性映射键集合仍需回包佐证。 |
| `fashionId/ownFashionIds` | 18 张均穿本卡默认时装，单卡表各只有这一时装的非零获得时间。用扩展归档的 `GetAllCardFashionRsp` 对照，18 个默认时装的全局与单卡时间一一相同。`10000132` 对应 `12001321`，`10000117` 的默认配装为 `12001171`。 | 第一次奖励如何处理账号已拥有该时装、时间取何时和何时广播，缺开箱前后样本。 |
| `wearBadgeUids/badgeSuitIds/badgeAttributes/badgeId2Levels` | 18 张低等级样本均为空。协议把穿戴关系与属性加成独立建模。 | 原包能证这些字段的可读空态，未覆盖发卡时是否存在额外联动。 |
| `focus/handBookReward` | 18 张样本 `focus=false`。其中 5 张 `handBookReward=false`，13 张为 `true`。图鉴原窗口能单独领取，并把已有卡的这一标志改为真。低等级下 `true` 可来自后续领取。 | `false` 与新卡待领相符，缺该礼包首次发卡的标志及图鉴红点联动证据。 |

字段定义、卡行缓存与图鉴消费见 [CardInfo](../build/protocol-current.proto#L3766) · [图鉴领取](game-source-134405/StoryWindow.lua#L723)。

### 计算表与原卡册字段的差异

用只读脚本按原 `CardData.CalculatorCardAttr` 的基础分支复算，输入为冻结的 `BaseCard`、`BaseCardLevelUp`、`BaseCardQualityUp`、`BaseSkillLevelUp`、`BaseAttribute`。按角色的等级、突破、技能等级读取加法与比例。计算形状共 43 键，并将当前 HP 设为生命上限。18 张原低等级卡册行都有相同的 19 键，包含某些值为零的字段，省略当前 HP `40000101` 和非零的克制属性。其键集合为 `40000102–04`、`40000201–05`、`40000301–09`、`40000313–14`。因此可复算观察到的 19 项，直接将 43 项计算表作为原服务器 `CardInfo.attributes` 会扩大载荷。现有 `OfflineGacha` 使用完整计算表，应仅作为本地实现参照。 [基础计算](game-source-134405/CardData.lua#L231) · [当前 HP 补入](game-source-134405/CardData.lua#L444) · [战力权重表](game-source-134405/BaseAttribute.lua#L2) · [离线卡档构造](../patches/lua/OfflineGacha.lua#L819)

## 已持有角色的单份自选转换

原 `ItemTipsWindow` 确认按钮为指定选项固定发送 `UseItemReq.count=1`，`params` 用原始的 1-based 选项索引。已持有时，先判断 `grade >= grade_max`，然后独立判断 `convert_item` 的库存总量 `>= grade_max`。任一条件成立，确认框以 `change_item_full` 预览奖励。其余已持有情况展示 `change_item`。`ActorData.GetItemCount` 按 `itemId` 跨堆求和，没有额外套用剩余觉醒等级或过期过滤。以 `10000117` 为例，任一阈值达到 5 即预览 `21000202×28`。觉醒 4 且持有 `21070117×4` 时预览 `21070117×1` 和 `21000202×12`。 [原确认路径与两阈值](game-source-134405/ItemTipsWindow.lua#L833) · [库存求和](game-source-134405/ActorData.lua#L273) · [转换表](game-source-134405/BaseCard.lua#L2148)

**可以独立实现已有卡单份转换的客户端规则。** 检查已持有、按上述两阈值选出确定的奖品清单，该路径不依赖新卡初值。协议为 `UseItemRsp.items`，重复展示按 `item.itemId`、`isNew=false` 和 `changeItem` 消费。现有捕获没有该操作的成功回包，精确 `uid` 取值、附带通知和发包时序待证，原服逐字段一致的验收须等同路径样本。数量大于 1、交易中连续奖励影响门槛以及其他来源的重复规则均继续暂挂。 [UseItem 结构](../build/protocol-current.proto#L6448) · [原重复展示](game-source-134405/LotteryPaintingShowWindow.lua#L38)
