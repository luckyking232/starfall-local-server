# 第 2 期丰收市集修复复审

固定增量 `12a2b153a3bff0212ec47ac8d9d0b8d3c4b3536e..ce3cc62b98a629a40319c5b21c06a9bd8446375d`，修复实现 `09aa9cb859e803df250ebdee6b358f8ca9087bf9`。

## 规格符合度

- ✅ 初评的 Important 已闭合。外置加载器在首次普通确认时安装保护，也覆盖已缓存原模块。每个原确认的成功回调只能关闭自己发单的窗口。旧普通成功回包保留原监听和已提交成交，当前历史确认保持有效。`patches/offline.lua:49-60`、`:103-108`、`patches/lua/OfflineHistoricalMarketUI.lua:55-109`、`tests/lua/offline_historical_market_test.lua:73-119`。
- ✅ 同一个投递序列中，`110202` 原监听仍处理普通成交与奖品，`110803` 原监听仍写入私有整表并调用原奖窗入口。两次有效奖励各到达一次 `GetItemTips.Show`，现行历史回调随后关闭自己的确认，两个等待项均释放。`outputs/game-source-134405/ShopService.lua:40-46`、`outputs/game-source-134405/ActivityDungeonService.lua:44-48`、`tests/lua/offline_historical_market_test.lua:107-119`。
- ✅ 回顾 `10815` 和回归 `10823` 的合成成功经由冻结原监听及回调验证。关窗或重入后，回归原后续回调仍取发单窗的数据。生产两 RPC 仍暂挂。原卡类确认在 `InitToken` 中构造的窗关闭回调也获得自己的视图环境，此项为静态核对。`patches/lua/OfflineHistoricalMarketUI.lua:67-75`、`:100-107`、`outputs/game-source-134405/ShopTokensTipsWindow.lua:151-178`、`:355-376`、`tests/lua/offline_historical_market_test.lua:190-254`。
- ⚠️ APK 上两笔回包交错时的奖页可见性待实测。宿主 `GetItemTips.Show` 将入参追加到数组，记录两次监听调用。冻结 Lua 中两笔物品奖励均打开 `GetItemTipsWindow`，该窗配置 `notReopen = true`。如果首个实例在第二次调用时已被判为打开，原 `OpenWindowWithFullArg` 会拒绝第二次打开。APK 要核对实际窗口状态、原生 `pb` 和奖页渲染，核对两笔库存与限量入账。`tests/lua/offline_historical_mini2_test.lua:218`、`outputs/game-source-134405/GetItemTips.lua:50-51`、`outputs/game-source-134405/LuaWinRegister.lua:236-241`、`outputs/game-source-134405/UIHelper.lua:45-72`。

## 问题

### Minor

- `outputs/codex-historical-market-report.md:60` 的“两个正常奖励都可见”宜改为“两次成功监听均调用原奖窗入口”。断言统计宿主记录的调用次数，实际渲染待 APK 核对。`tests/lua/offline_historical_mini2_test.lua:218`、`tests/lua/offline_historical_market_test.lua:113-119`。

## 检查记录

- 修复报告记录原交错复现 RED、两条回归 GREEN，以及修复后指定组合 105 通过、0 跳过、53.27 秒。初版全量 392 通过为修复前记录。二审核对固定增量、冻结原购买和奖窗调用链及断言，沿用实现者运行证据。`outputs/codex-historical-market-report.md:49-50`、`:64-66`。

## 评估

**任务质量** Approved。原 Important 已由最早确认窗入口的代次约束和交错回归消除。候选保留原奖窗行为，原生单实例边界列入实机核验。

---
# 第 2 期丰收市集独立复审

固定包 `d977d8cf0be73de5607cdbacd433917be34f5f02..12a2b153a3bff0212ec47ac8d9d0b8d3c4b3536e`，实现 `db8cafc6ec7a04b5d013af69337a5a38c1fb784a`。

## 规格符合度

- ❌ 旧普通商店的成功回包可以关闭新开的历史确认窗，未满足共享确认窗切换后的回调隔离。`patches/lua/OfflineHistoricalMarketUI.lua:179-204`、`outputs/game-source-134405/ShopTokensTipsWindow.lua:373-376`。
- ✅ 冻结原表 18 格保留。12 格有限永久物品按原表麦穗价格、奖项元组及限量处理，三项权益及三格不限量分别拒绝。范围核对覆盖冻结 `BaseActivity`、`BaseActivityStageConfig`、`BaseActivityShop`、`BaseActivityStageGame`、`BaseActivityShopGrid` 和 `BaseItem` 的对应行。`patches/lua/OfflineHistoricalMarket.lua:5-20`、`:37-68`、`outputs/game-source-134405/BaseActivityShopGrid.lua:2054-2287`、`tests/lua/offline_historical_market_test.lua:84-117`、`:236-272`、`docs/original-rule-gap-register.md:32-33`。
- ✅ 原确认仅发送 `10803` 的 `gridId` 和 `buyCount`。原 `110803` 监听整表换入当前私有视图，原奖窗和确认回调继续执行。原普通活动 `curShowId` 和记账透传隔离，`10815` 与 `10823` 保持各自协议。`patches/lua/OfflineHistoricalMarketUI.lua:71-97`、`:236-257`、`outputs/game-source-134405/ActivityDungeonData.lua:70-73`、`tests/lua/offline_historical_market_test.lua:49-55`、`:352-387`、`tools/rpc_coverage.py:138-141`。
- ⚠️ 原生 `pb`、Unity/FairyGUI 资源时序、原奖窗渲染及研究档冷启需继续实机核对。宿主使用冻结指令重新汇编的原窗口、服务、Net/Handler/MsgWaiter 和替身二进制 codec。`outputs/codex-historical-market-report.md:38-42`、`:54-56`、`tests/test_offline_historical_market_lua.py:8-27`。

## 优点

- `settle_once` 统一保存本人有效永久麦穗扣减、真实库存奖励 UID、整表计数和不可变回执。坏归属、溢出、多堆或有效限期堆及写盘失败在该事务边界拒绝。`patches/lua/OfflineHistoricalMarket.lua:91-137`、`patches/lua/OfflineBag.lua:226-251`、`tests/lua/offline_historical_market_test.lua:185-234`。既有 `OfflineProfile.lua:271` 的事务契约及 `OfflineBootstrap.lua:769,808-813` 的无外层体力时钟、提交后缓存同步路径已聚焦核对。
- 私有投递读取当前账本整表，旧回执保留原奖励与计数快照。历史确认及加载回调绑定原视图，旧响应分支释放原等待项，安装错误按逆序尝试所有已触及撤销。`patches/lua/OfflineHistoricalMarketUI.lua:11-20`、`:159-193`、`:236-257`、`patches/lua/OfflineBootstrap.lua:885-901`、`patches/lua/OfflineHistoricalMiniGameUI.lua:66-82`、`tests/lua/offline_historical_market_test.lua:57-78`、`:122-163`、`:273-310`。
- 首笔购买的 100 麦穗来自宿主驱动的原小游戏正分局及原日奖，目录穷举另外使用明确标注的库存夹具。测试覆盖真实主备文件及切槽。`tests/lua/offline_historical_mini2_test.lua:500-512`、`tests/lua/offline_historical_market_test.lua:236-244`、`:311-347`。

## 问题

### Important

- **旧普通确认回包关闭新历史确认窗。** `patches/lua/OfflineHistoricalMarketUI.lua:179-204` 给历史 `10803` 的成功回调加代次校验，普通 `10202` 的成功回调仍直接按窗口名关闭共享确认窗。冻结原确认的回顾和回归成功分支也按窗口名关闭窗口，本候选中的这两个 RPC 仍暂挂。冻结普通购买 `110202` 成功回包通过 `Net.lua:72-75` 执行旧回调。若新历史确认已经发出请求，新交易可以已提交，随后因视图被旧回调关闭而走迟到丢弃分支，玩家看不到此次领奖。修复时让共享确认发起的所有成功回调在执行窗体动作前验证自己的确认窗代次，保留原普通事务、原服务监听及可用分支回调。`outputs/game-source-134405/ShopTokensTipsWindow.lua:350-376`、`patches/lua/OfflineBootstrap.lua:885-904`、`tests/lua/offline_historical_market_test.lua:389-405`。

## 检查记录

- 一次聚焦宿主复现使用全量留存的冻结市场字节码，只在临时档运行。普通确认发出 `10202` → 在投递前关闭普通确认 → 打开本地历史市集及金币确认 → 投递 `110202`。断言 `old ordinary shop reply closed new historical confirmation` 失败。探针插在 `tests/lua/offline_historical_market_test.lua:400` 的点击与 `:401` 的 `flush()` 之间。普通沙箱无法启动 Lua，受控原命令获得该结果。未重跑全量。
- 实施记录提供定向 121 通过、0 跳过、66.61 秒，全量 392 通过、0 跳过、174.61 秒。生成台账的 `10803` 为部分实施，`10815`、`10823` 各自暂挂。`outputs/codex-historical-market-report.md:49-52`、`outputs/codex-rpc-coverage-current.json:229-235`。

## 评估

**任务质量** Needs fixes。整笔兑换与账本边界吻合，已复现的普通到历史确认切换会丢失有效历史窗口。修复共享确认回调归属并补交叉回归后再复审。
