# 已拥有角色的单份自选转换

## 原版证据

- 冻结 `BaseItem` 的 `21090005` 为 `type=202`、`select_type=2`，`effect_value` 与 `view_item` 第 2 项均为 `2:10000117:1`。第二个实测包 `21090301` 的第 13 项为 `2:10000132:1`。只读扫描了 8 个 `select_type=2` 的原包，逐项核对两列顺序、类型 2、数量 1。182 个不同选项角色均具备原转换配置，两套转换都是已存在的永久普通物品。 [21090005](game-source-134405/BaseItem.lua#L5805) · [21090301](game-source-134405/BaseItem.lua#L7708)
- `ItemTipsWindow` 按 `view_item` 建 1-based `indexMap`，确认时传自己的 `itemUid`、固定数量 1 和原选项。预览先比 `cardInfo.grade >= grade_max`，再独立比较原 `ActorData.GetItemCount(convert_item) >= grade_max`。`10000117` 两个比较的门槛均为 5。两项均未到门槛给 `21070117×1`、`21000202×12`，任一等于门槛给 `21000202×28`。`ActorData` 原预览直接按物品 ID 加和，离线落账沿用既有有效库存条件，排除明确外来、到期、零数及负数的堆。 [映射与选卡](game-source-134405/ItemTipsWindow.lua#L687) · [确认与门槛](game-source-134405/ItemTipsWindow.lua#L833) · [原库存求和](game-source-134405/ActorData.lua#L273) · [转换表](game-source-134405/BaseCard.lua#L2148)
- `BagService` 以 `tostring(selectIndex)` 发送原 `UseItemReq`。`UseItemRsp.items` 由原 `GetItemTips.Show` 将角色 `DropTuple` 交给立绘结果，并可从 `changeItem` 提取补偿。`LotteryPaintingShowWindow` 消费 `item.itemId`、`isNew` 及嵌套 `changeItem`。 [发送者](game-source-134405/BagService.lua#L20) · [提示分流](game-source-134405/GetItemTips.lua#L3) · [补偿列表](game-source-134405/GetItemTips.lua#L79) · [立绘消费者](game-source-134405/LotteryPaintingShowWindow.lua#L38) · [元组协议](../build/protocol-current.proto#L3873) · [UseItem 协议](../build/protocol-current.proto#L6448)

## 实现与自审

- `OfflineBag.lua` 的新分支限定于 `UseItemReq` 中 `type=202`、`select_type=2` 且展示索引与实际载荷一致的单份已拥有角色。继续使用原背包入口的 UID、有效归属与到期时间、来源堆数量、等级、正整数请求量检查。角色身份与两项阈值均从同一事务视图读取。选定分支的转换配置缺失时整笔拒绝。 [入口](../patches/lua/OfflineBag.lua#L140) · [阈值与奖励计划](../patches/lua/OfflineBag.lua#L103)
- `rewardEntries` 保持为模块内辅助函数，两个调用方是既有普通礼包解析和本次角色转换规划，底层继续使用已有 `parse_permanent_item_reward` 和 `grant_permanent_item`。现有事务草稿先落入所有普通奖励，再扣准确来源 UID，保留消耗前的 UID 预留。输出保留单一 `tupleType=2`、真实卡 ID、数量 1、既有 `cardUid`、`isNew=false`，每项 `changeItem` 为 `tupleType=1`、实际库存 UID 和实际获得数量。 [奖项解析](../patches/lua/OfflineBag.lua#L88) · [事务写入](../patches/lua/OfflineBag.lua#L234)
- 沿用交易回执、序号整数规范化和 `OfflineProfile.settle_once`。磁盘原档、备份与冷读回执随现有事务处理，成功回执先于时钟、来源库存和配置的重新校验。此前已存在的 Bootstrap 体力前置豁免和 `ActorData.SaveItemData` 库存更新足够，生产 Bootstrap 无需改动。自选奖只产生通常的库存同步及响应。角色、卡同步键、技能、衣柜、穿戴与徽章按测试保留。台账维持 `UseItemReq=implemented_partial`，汇总仍为 107 完整、7 部分、1 缺证禁用、115 路由。 [回执](../patches/lua/OfflineBag.lua#L292) · [持久事务](../patches/lua/OfflineProfile.lua#L247) · [Bootstrap 体力与库存](../patches/lua/OfflineBootstrap.lua#L679) · [库存消费者](game-source-134405/ActorData.lua#L69) · [台账回归](../tests/test_rpc_coverage.py#L307)

## RED

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k owned_card_choice --tb=short --basetemp=build/pytest-owned-card-choice
```

普通沙箱启动 Lua 5.4 子进程返回 `WinError 623`，以受控权限重跑同一命令。在基线 `474177cbbedf8fc9702052098e3743a6f060eecb` 接通原窗口测试时钟后，运行得到 `8 failed, 1 passed, 15 deselected in 1.06s`。7 个正例走到原响应路由，全部给出 `owned single-card choice settles successfully: expected 0, got -1000`。暂挂用例收到了旧的统一实体奖励原因。请求校验用例通过。

```powershell
python -B -m pytest -q tests/test_offline_bootstrap_lua.py -k 'missing-full-rule or transaction-failure or (owned_card_choice and replay)' --tb=short --basetemp=build/pytest-owned-card-choice
```

首版补查得到 `1 failed, 2 passed, 23 deselected in 0.60s`。当原配置缺失满额行时，Lua 的 `and/or` 表达式落入普通奖励并调用了成功回调。改为显式选择后，缺满额配置返回拒绝。后两例分别验证事务写入中的 UID 分配失败和备份回执恢复。

## GREEN 聚焦

```powershell
python -B -m pytest -q tests/test_offline_bag_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-owned-card-choice
```

`56 passed in 5.18s`。11 个专项用例覆盖普通预览、两项恰等门槛、另一真实包及角色、外来/到期/零数/负数库存、无效索引及数量与等级、首次及多份暂挂、缺奖项配置、事务中途失败和磁盘回执。四个原窗口场景执行 `ItemTipsWindow.OnInit`、选择按钮、实际卡片渲染回调、确认弹窗和 `BagService`，由原 `MsgWaiter` 的回调及 `GetItemTips` 读取结果。断言响应前 `ActorData` 已更新、主档与备份字节、revision、独立档、等值浮点序号与 64 位账号/物品/角色 UID。 [专项用例](../tests/lua/offline_owned_card_choice_test.lua) · [Bootstrap 测试接线](../tests/lua/offline_bootstrap_test.lua#L647)

## 完整标准测试

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-owned-card-choice
```

`273 passed in 70.51s (0:01:10)`。

## 推导与待证

持续使用已拥有 `CardInfo.cardUid` 是离线协议的稳定身份选择。同来源成功样本的 `DropTuple.uid`、通知明细及顺序仍待原服实测。主机测试的 FairyGUI/C# 与 pb 边界使用替身，真实 Lua 客户端链路、磁盘保存和协议表形状由该测试验证。原生 pb 与设备视觉另由主代理核对。首次发卡的同来源初态与通知、多份角色逐份补偿、徽章随机初态和时装特殊分支仍暂挂。 [卡初态证据](codex-card-initial-state-evidence.md) · [实体契约](codex-entity-reward-contracts.md)

## 提交

`b68ed3a8554c1db20a7870f23816e9434968786b`，`Settle owned-card choice rewards in the bag transaction`。`git diff --cached --check` 和提交范围 `git diff --check HEAD^ HEAD` 均退出 0。提交包含 `patches/lua/OfflineBag.lua`、`tests/lua/offline_owned_card_choice_test.lua`、`tests/lua/offline_bootstrap_test.lua`、`tests/test_offline_bootstrap_lua.py` 和 `tests/test_rpc_coverage.py`。沿用基线提交的 `Codex <codex@local.invalid>` 单次提交身份。
