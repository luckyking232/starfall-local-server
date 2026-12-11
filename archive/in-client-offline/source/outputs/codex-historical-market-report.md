# 第 2 期丰收市集固定兑换实施记录

实现提交 `db8cafc6ec7a04b5d013af69337a5a38c1fb784a`，基线 `d977d8cf0be73de5607cdbacd433917be34f5f02`。

设置里的“本地历史模式”新增“丰收市集”。入口沿原 `Activity2ShopWindow` 显示 18 格，原 `ShopTokensTipsWindow` 处理购买数量和确认。原确认发送 `10803`，成功由原 `ActivityDungeonService` 的 `110803` 监听调用奖窗、刷新格子并触发原确认回调。历史窗口的时间区显示“本地历史模式”。 [兑换契约](codex-historical-exchange-contracts.md) [原集市适配](../patches/lua/OfflineHistoricalMarketUI.lua)

## 原表核准

已核准 12 格的奖项首字段均为 `TUPLE_TYPE.ITEM=1`，对应 `BaseItem` 为无到期字段的固定库存物品。价格和限量取冻结货格配置，奖项数量按原确认数量相乘。 [原货格](game-source-134405/BaseActivityShopGrid.lua#L2054) [领域实现](../patches/lua/OfflineHistoricalMarket.lua)

| 货格 | 麦穗／件 | 库存奖项／件 | 库存物品类型 | 总限量 |
| --- | ---: | --- | ---: | ---: |
| 70430201 | 1,000 | 奇迹留影 `21100004` ×1 | 102 | 5 |
| 70430202 | 1,000 | 命运留影 `21100001` ×1 | 102 | 5 |
| 70430203 | 400 | 源晶 `21000002` ×1 | 2 | 5 |
| 70430215 | 40 | 璀璨宝匣(4★) `21090009` ×1 | 202 | 20 |
| 70430216 | 100 | 修行秘录·Ⅲ `21040003` ×1 | 102 | 4 |
| 70430217 | 150 | 赤玉灵石 `21020014` ×1 | 102 | 3 |
| 70430218 | 100 | 矛头石精 `21020007` ×1 | 102 | 3 |
| 70430219 | 50 | 褐晶石 `21020002` ×1 | 102 | 3 |
| 70430220 | 50 | 异刃之证 `21030201` ×1 | 102 | 3 |
| 70430221 | 40 | 金币 `21000003` ×5,000 | 3 | 100 |
| 70430222 | 40 | 映像符石 `21010001` ×4,000 | 101 | 100 |
| 70430223 | 40 | 上品磨石 `21010103` ×2 | 105 | 100 |

`70430203` 入账源晶物品，转换沿背包原本的使用入口。`70430215` 入账自选箱本体。其配置里三项 `TupleType=3` 奖励是后续开箱的实体徽章候选。 [源晶](game-source-134405/BaseItem.lua#L22) [自选箱](game-source-134405/BaseItem.lua#L5931) [规则缺证台账](../docs/original-rule-gap-register.md)

## 事务和窗体来源

- `70060502 → 70440002 → show_id=2 → 70420002 → 21001002` 与丰盈仓廪 `70441002` 使用同一玩家库存。账本按存档、活动和店隔离，交易键为 `historicalMarket:<slot>:70060502:70420002:<session>:<sequence>`，回执绑定货格和购买数量。`settle_once` 一次提交扣币、物品和实际 UID、累计次数及回执。首次成功建立账本，同键重送沿用原回执。 [领域实现](../patches/lua/OfflineHistoricalMarket.lua) [既有 Profile](../patches/lua/OfflineProfile.lua#L271)
- 私有设置入口的集市窗口、原货格送出的确认参数、确认窗代次和原请求 table 身份在内存绑定。原消息仍只有 `gridId` 和 `buyCount`。原监听在私有投递期间只更新本次活动的 `boughtItem` 整表，并刷新本视图。旧回执仍保留原奖励和原表。投递时按当前账本重建已购表，窗口失效时释放原等待项；旧确认回调无法关闭新的确认窗。普通活动、普通商店、回顾和回归走各自的协议及缓存。 [窗口及监听](../patches/lua/OfflineHistoricalMarketUI.lua) [共用派发](../patches/lua/OfflineHistoricalMiniGameUI.lua) [路由](../patches/lua/OfflineBootstrap.lua)
- 源库存沿用 Bag 的持有者、有效期和 UID 核验，已证明的兑换覆盖本人单个有效永久麦穗堆。奖品入账使用原库存的精确 64 位 UID，或通过现有分配器生成新 UID。历史写请求跳过外层体力时钟，成功后从已提交快照同步 `ActorData`。 [库存实现](../patches/lua/OfflineBag.lua)

## 集中核对项

`70430211` 头像框、`70430212` 背景道具、`70430214` 曲目权益和 `70430231–70430233` 不限量计数继续展示原商品，确认时给出具体原因并保持零写。未捕获同版兑换回包、原服库存推送顺序、麦穗多堆扣减次序和限期堆规则。原活动重开、轮换、跨日重置及刷新待核对。 [原规则缺证台账](../docs/original-rule-gap-register.md)

## 宿主验证

集市、共用确认、活动购买、回顾、回归、普通商店 Service、Net、Handler 和 MsgWaiter 从冻结 `134405` 指令和常量重新汇编为 Lua 5.4 宿主字节码。原 Protoc 解析原 schema，宿主二进制接口处理 `Msg`、`10803` 和 `110803`，覆盖 int32 map 和精确 int64 UID；原生 `pb`、Unity、FairyGUI、物理接触、资源完成时机及奖窗渲染由宿主替身提供。Profile 主备保存在真实测试文件。 [宿主入口](../tests/test_offline_historical_market_lua.py) [断言](../tests/lua/offline_historical_market_test.lua)

首笔麦穗由原丰盈仓廪窗口经正分局、原日奖按钮得到。原金币确认默认 1 份，麦穗 100→60，金币 0→5,000，该格剩余 100→99。第二笔原精良商品确认后余额 20，整表保留两处限量。另测 12 格实际原控件、有限两份与单格售罄，坏归属、数量边界、他人和过期堆、库存溢出与磁盘失败。验证了重送、再入、旧回包投影、原商店 10202、回顾 10815、回归 10823、同号普通活动、原窗口延迟、安装撤销失败恢复、切小游戏、另槽与冷启。 [宿主原游戏与集市链接](../tests/lua/offline_historical_mini2_test.lua)

| 测试 | 命令和结果 |
| --- | --- |
| 入口 RED | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py --basetemp=build/pytest-historical-market-red`。普通沙箱报 Lua `WinError 623`，同命令受控重跑时 3 例以“预期设置 6 行、实际 5 行”失败。 |
| 初始 GREEN | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py --basetemp=build/pytest-historical-market-green`，3 通过。 |
| 边界 RED 和 GREEN | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py --basetemp=build/pytest-historical-market-cases`。扩展用例复现畸形数量先进入编码，修复并补齐宿主条件后 8 通过。 |
| 定向交叉回归 | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_rpc_coverage.py --basetemp=build/pytest-historical-market-focused`，121 通过，0 跳过，66.61 秒。 |
| 标准全量 | `python -B -m pytest -q --tb=short --basetemp=build/pytest-historical-market-full`，392 通过，0 跳过，174.61 秒。 |

RPC 台账生成结果为实调用 296 条，路由 127 条，部分实施 21 条。10803 记为部分实施，10815 和 10823 保持各自入口。 [覆盖生成器](../tools/rpc_coverage.py) [本轮台账](codex-rpc-coverage-current.json)

## 独立复审后的共用确认窗修复

修复提交 `09aa9cb859e803df250ebdee6b358f8ca9087bf9`。旧普通商店确认发出 `10202` 后，即使用户已关掉该窗，迟到的 `110202` 仍会执行原成功回调。回调按共享窗口名关窗，可能关掉已打开、仍在加载或已发出购买的历史确认。 [独立复审](codex-historical-market-review.md)

外置加载器在原 `ShopTokensTipsWindow` 第一次加载时装入代次保护，覆盖首次访问历史集市之前发出的普通购买。原成功回调只能关闭发单确认窗，原监听继续处理合法成交及奖窗。两个原购买分支创建的成功回调都带有发单窗的关闭权限，回归特典原后续回调保留发单时的来源参数。 [外置加载器](../patches/offline.lua) [确认窗生命周期](../patches/lua/OfflineHistoricalMarketUI.lua)

宿主验证了普通同格同数量重开、历史确认异步就绪和历史确认已发包。两次成功监听均调用原奖窗入口。原 `GetItemTipsWindow` 采用 `notReopen` 单实例设置，连续奖励实际出页的条件待原 UI 核验。回顾和回归用合成成功响应驱动冻结原监听与原成功回调，覆盖普通回顾到历史、回归同格重开、回归关窗重入及原来源的后续回调。生产回顾和回归仍保留原有暂挂。 [窗口交错断言](../tests/lua/offline_historical_market_test.lua)

| 测试 | 命令和结果 |
| --- | --- |
| 回调 RED | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py -k shared-confirmation --basetemp=build/pytest-historical-market-callback-red`，1 失败，8 筛除。旧 `110202` 关闭了未就绪的新历史确认。 |
| 回调 GREEN | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py -k 'shared-confirmation or adjacent-callbacks' --basetemp=build/pytest-historical-market-callback-green`，2 通过，8 筛除，4.96 秒。 |
| 修复后定向回归 | `python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_loader_lua.py --basetemp=build/pytest-historical-market-callback-focused`，105 通过，0 跳过，53.27 秒。 |

## 实机待验

设备接续使用独立审核后生成的不可变包，以及实际小游戏奖励所得 700 麦穗的保留研究档。先核对保留档余额，然后走原确认、原奖窗、第二次购买、拒绝分支与冷启。首笔 `70430221 ×1` 的本地预期为麦穗 700→660、金币增加 5,000、格子余量 100→99。此处交付的是宿主验证结果。 [设备复核计划](../docs/superpowers/plans/2026-12-08-historical-market-task.md)
