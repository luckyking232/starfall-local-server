# 丰收市集有据固定兑换 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** 接通第2期原丰收市集、原购买确认及有据固定兑换，让原小游戏真正获得的麦穗可消费并持久恢复。

**Architecture:** 复用两期小游戏已审历史作用域和现有Profile/Bag事务，原Activity2ShopWindow与ShopTokensTipsWindow继续渲染、选择数量和发送10803。领域只接纳私有历史窗口原购买来源，以原BaseActivityShopGrid校验价格、有限次数和永久物品奖励；读取普通活动与商店不受影响。

**Tech Stack:** Lua5.4、冻结134405原UI/服务/协议、Profile原子事务、pytest/Lua宿主及原Android客户端。

## Global Constraints

- 用户要求：“保持原版要求，缺证据的分支暂挂，最后集中核对”。不能按缺真实回包就把所有已证固定标价归为未知，也不推断隐藏奖励、限期权益或日界。
- 原映射70060502→70440002→show_id2→shop70420002→代币21001002，与原小游戏70441002同一个活动、独立存档的历史上下文。
- 明确“本地历史模式”，不造运营endStamp、真实支付、真人在线或实际当前活动；原价格、奖品、原UI和购买按钮保留。
- 先在已独立批准Mini1稳定基线执行，禁止与另一实现者同时修改共享桥。原Mini2 Physics及冻结原文件只读，不动设备、正式档、根STATE/SDD。

## Task 1: 原集市固定货格、事务与恢复

**Files:** 新建patches/lua/OfflineHistoricalMarket.lua及窄UI适配（可命名OfflineHistoricalMarketUI.lua）；最少修改Bootstrap、外置模块清单、历史设置菜单/共享桥、coverage与缺证登记。复用现有历史会话、请求和原监听隔离，不复制整份大UI桥、不重写ShopTokensTipsWindow或通用事务核心。新增tests/test_offline_historical_market_lua.py及对应Lua原窗口测试，补现有共用桥/覆盖用例。

**Interfaces:** 消费现有Profile.settle_once和Bag纯函数、Bootstrap同步ActorData物品缓存，以及已审历史runtime显式注入的来源和派发机制。生产接口按原ActivityStageShopBuyReq{gridId,buyCount}→ActivityStageShopBuyRsp{rewards,boughtItem}，不得增加protobuf业务字段。稳定本地购买身份和记录保存在slot/活动/商店私有账本，不能从普通GetActivityAllRsp倒灌或写回真实归档。

- [ ] **Step 1: 依据与RED。** 先读outputs/codex-historical-exchange-contracts.md、原Activity2ShopWindow/ShopTokensTipsWindow/ActivityDungeonService及原配置/协议，核对12个候选有限纯物品格的BaseItem特性。原表18格，有限普通永久物品候选为70430201、70430202、70430203、70430215、70430216、70430217、70430218、70430219、70430220、70430221、70430222、70430223；70430211/70430212权益、70430214音乐，以及70430231/70430232/70430233无限格不在已证写入范围。不能用展示货格type当TupleType。

```lua
-- 原UI实际的首笔可测交易，源是已领取原小游戏奖励，禁止夹具发币冒充奖励。
-- 70430221: sell_price={"1:21001002:40"}, item={"1:21000003:5000"}, sell_limit_time=100
local request = {gridId=70430221,buyCount=1}
-- 当前实际研究档700麦穗时应700→660，金币696255→701255，累计0→1，剩余100→99。
-- 若从只领日奖档起则100→60；不为匹配示例回滚或覆写已有研究进度。
```

使用冻结原集市、确认窗和Service的可执行Lua建立RED。独立历史入口应能实点原集市；可在现有历史设置列表添加独立“丰收市集”行，保留原设置、两小游戏及正常活动入口。原集市运营倒计时在此私有视图显示本地历史模式，不能塞入伪造未来endStamp来绕过过期检查。

- [ ] **Step 2: 领域与原子交易。** 校验原活动/分期/店/货格/代币完整归属、正整数int32数量、原价及原奖品元组、已购int32计数、有限总上限和有效本人库存。按原确认窗的费用×buyCount、奖品×buyCount与限量计算，原UI允许的正常有限批量不得任意改价；如果某商品BaseItem限制新增权益/到期/实体等缺证，扣费前给具体原因并登记该格。成本、奖励、次数、UID及收据一次settle_once提交。余额不足/超限/坏归属/坏序号/溢出/写盘失败全回滚，不发成功、不走外层体力时钟。

```lua
-- 返回该历史活动的完整购买次数表；原消费者整表替换。
local response = {rewards={actualDropTuple},boughtItem=currentHistoricalBoughtItem}
-- 只读空状态零写；第一次真实成功才建立账本。
-- same session/sequence重放返回原不可变回执，不再扣40/发5000。
-- 新的原确认点击即新的购买；不要把同格同数量的两次购买合并。
```

库存更新复用现有正确owner/64位UID/永久库存处理，禁止越过Bag int32奖品和int64库存边界；多堆扣除原序和有效期规则需复用已有有据实现，若不覆盖则先明确限制，不能随意挑他人/到期堆。DropTuple用真实本地库存UID，本地必要通知顺序不伪称原服精确顺序。

- [ ] **Step 3: 原UI来源与完整缓存。** 仅历史市集的当前原确认窗发包可授权。本原RPC没有activityId，要把gridId/buyCount的原表身份、当前窗口及历史会话代次绑定在内存，防普通同ID/回顾10815/回归10823/其它期/旧确认窗/重入发送偷用。原ActivityDungeonService监听在本回应期间只改私有boughtItem，原GetItemTips和原刷新/回调照常执行；不让原全局curShowId串档。所有活动格次数整表保留，刷新原限购数量、ActorData余额、数量选择器及售罄状态。

历史成功回执可读，但迟到旧快照不能把当前已购量回退；使用投递前当前账本投影或同等已审模式，原收据本身保持原文。关闭/退出/切期后旧异步Init/SetViewAsync/确认/响应不得认领新窗口；原MsgWaiter必须释放。普通原商店、普通活动和两小游戏的缓存及已提交权益保留。原窗口锚点先检查、安装全或无、每一项undo失败仍继续其它回滚。

- [ ] **Step 4: 缺证收口。** 70430211头像框、70430212背景道具、70430214曲目新增/重复授权，以及无限格回包计数、活动重开/轮换/跨日/刷新/代币到期等待原证据；原窗口显示真实原商品并给短且具体原因，不伪成功。原普通商城支付禁用继续，不把麦穗兑换冒充付费。原12候选格逐一核准后实施所有已证永久固定物品，不以只买一笔金币宣称整个集市或全部历史活动完成。

- [ ] **Step 5: GREEN、交叉回归与交付。** 用真实Profile主备字节、原codec/Service/Handler/Waiter与冻结原窗口，覆盖原商品→原数量确认→成功奖窗/余额/限购、一笔金币及另一格或有限多份、重复同key、新确认第二买、整表保留、旧回复迟到、售罄/不足/坏期归属、精确int64UID、库存/数量边界、原子失败、冷启/另slot与普通商店独立。历史Mini1/Mini2/普通同ID及回顾分支对照；旧确认窗与新同格同数量、异步OnInit/SetViewAsync延迟、关闭后回调均有针对性断言。

聚焦命令按新增及已存在文件核准：`python -B -m pytest -q --tb=short tests/test_offline_historical_market_lua.py tests/test_offline_historical_mini1_lua.py tests/test_offline_historical_mini2_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_profile_lua.py tests/test_rpc_coverage.py --basetemp=build/pytest-historical-market-focused`。随后一次标准`python -B -m pytest -q --tb=short --basetemp=build/pytest-historical-market-full`；关键原字节码场景不可跳过后称全绿。自审/diff --check，显式提交任务文件，输出outputs/codex-historical-market-report.md：依据→行为、12格核准结果、剩余缺证、RED/GREEN准确命令/输出/提交、本地身份映射与宿主替身范围、实机待验。

根独立复审通过后生成不可变包，用原小游戏实际700麦穗的保留研究档，走原购买、两次扣费/领奖、缺证拒绝、售罄/失败、旧回执和冷启；此前不称原APK完整集市验收。完整49期与所有其它阶段继续实施。
