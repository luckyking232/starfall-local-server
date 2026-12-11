# 背包已证交易报告

主代理实现；原代理只读建议另存 codex-bag-evidenced-agent-note.md，未将其当成代码完成证据。

## 支持范围与依据

按原 BaseItem.effect_value 处理普通物品：源晶2枚兑240欧泊；21090502选2开2枚获21100001×2；21090102选3获该组3枚印章；确定体力药与原自然恢复/1650上限；探索type107批量按指定UID原子兑换。输出真实DropTuple并在Bootstrap原回包前同步库存，零堆删除、有效期和原64位UID保留。本锁版确定礼包没有限期普通奖项（实扫0项）；缺少原生成到期戳依据的未来限期奖项预检暂挂，已有过期堆不叠奖、不延长。

原 BagService.UseItemReq 实际将nil转成字符串nil。测试执行未经修改的AbyssExploreService.SellItemsReq与AbyssExploreMgr.OpenShopExternal传入的卖出闭包，两者均按原map字段调用批量事务。其余锚点见 codex-seal-bag-contracts.md 背包段。

缺证暂挂：225…随机/兑换池；出售单价（原表无salePrice）；角色/徽章/时装实体创建和重复转换、券权益仍为有据但未完成的后续任务。21090055明确是徽章，未冒充普通物品发放。暂挂-1000及具体原UI提示，不生成成功空回包、业务回执或额外体力时间写档。

## 事务与接入

OfflineBag.new(store,session,energy,clock)；bag:<Req>:<session>:<sequence>，旧回执在材料验证前返回。指定UID消费，不跨堆代扣；uin精确校验，nil/0兼容，外来和过期堆不消费/叠奖。失败抛错丢弃真实OfflineProfile事务副本。新奖品分配UID时保留所有原料UID，避免旧计数器落后时复用刚删的箱子身份。

OfflineEnergy仅增加纯add_in_profile组合接口，重用日界、自然恢复、容量校验，单一外层事务且没有嵌套结算。共享能源行按归属筛选，避免外来体力成为余额/加奖目标；分配UID检测占用与上限。未改变原购买/兑换协议。

## TDD与检查

- RED: python -B -m pytest -q tests/test_offline_bag_lua.py --tb=short --basetemp build/pytest-bag-red：10 failed，均为缺少OfflineBag模块。
- 归属RED: -k ownership：foreign energy 1630 ~= 1600；修复后保持外来1600不动、自己10→40，同时保留无关零堆。
- 台账RED: -k bag_coverage：UseItem误记implemented_local；修复后partial与disabled_evidence分别统计，无真实注册的模块不计入。
- UID RED: -k choice：reward cannot reuse the consumed source UID；修复将奖品分配放在原料身份释放之前。
- 聚焦: tests/test_offline_bag_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py，31 passed in 3.43s（最后UID修正后全量结果另附）。之前首次候选全量220 passed in 62.45s。
- Bootstrap拒绝和普通兑换覆盖原BagService入口、元数据不进protobuf、失败零写档/零库存通知、普通兑换原回调结构和派发缓存。

## 台账与边界

296个实际请求：114有路由，其中108沿用旧implemented_local口径、5partial、1disabled_evidence；182未接入。旧implemented_local不是全玩法已验收。新增UseItem partial，BatchUseItems原调用范围实现，SaleItem有证禁用。代码候选尚未实机部署；印章设备仍为独立批准9332ac6，不混入工作树。

## 自审与待核

已修外来体力奖励、无关零堆被清理、消费源UID复用三项。没有扩大为泛用批量开箱或构造徽章。进程崩溃耐久性沿用Profile已修的写入/备份恢复；跨进程并发写同槽仍不支持，当前单游戏进程单store串行。主代理将提供提交SHA和最终全量后交独立规格+质量评审。

最终候选全量：python -B -m pytest -q --tb=short --basetemp build/pytest-bag-full-final，220 passed in 70.94s。git diff --check无空白错误。
提交SHA：884a18b9d967c68219a30bbf8878fb266980a3f5；差异包codex-bag-evidenced-review.diff，BASE9332ac6。

## 独立评审修复

三项Important均已按真实RED修正，等待独立复审，不先宣称通过：

1. 单条乘算及整批汇总必须在事务提交前满足原ItemTuple.count int32范围；最大合法值2147483647通过。17895698个源晶的大额转换、两堆最大探索材料的汇总均零档/零回执拒绝，原正例仍有效。RED为invalid request succeeded。
2. 会话和Head.sequence规范为Lua整数后构造键，10/10.0及1/1.0同一回执；sequence按原uint32接受0、2147483648和4294967295，拒绝负数及4294967296。RED复现revision重复增加。
3. 在原archive消费独立分支新增bag-consumers，使用真实OfflineProfile、原ActorData和ActorService，64位UID导入后由原BagService发请求；回包派发前缓存已删除源晶并增加欧泊；缺池拒绝无写档无广播。真实AbyssExploreService.SellItemsRsp监听得到ITEMS_SOLD时，原库存已完成两项兑换；重建原ActorData并重新Bootstrap/Profile后，通过原ActorService全量读取保留结算。该分支的pb仍为边界适配替身，原设备编解码与商店画面待批准后实机验收，不混称。

原配置实际扫描：type2/202/203/205的普通奖项引用中limitTime项数0。撤销未经原服生成时间证实的通用限期奖励创建，预检显式暂挂。

修复后聚焦命令：python -B -m pytest -q tests/test_offline_bag_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp build/pytest-bag-review-final-focused，34 passed in3.19s。
修复后全量命令：python -B -m pytest -q --tb=short --basetemp build/pytest-bag-review-full，223 passed in63.97s。git diff --check无空白错误。
