# 原版招募证据与离线结算边界

以提交 `5e404fe` 和本地解包的 134405 为基线。建议保留原招募概率页、卡池快照、已有招募记录和同会话成功回执，暂挂所有新的 `DoGachaReq` 结算。当前 101 个池的完整出卡都依赖未证分配。五星边际率、70 抽义务及明确标记角色的 UP 份额可以独立校验。既有本地抽卡验收证明客户端可显示已结算的结果，原版完成口径仍按用户最新要求执行。 [用户要求](../STATE.md#L230) · [本地资源授权](../CORRECTIONS.md#L23) · [已验收的本地招募](../STATE.md#L144) · [前次复核第 2–4 节](codex-implemented-rule-boundaries.md#L11)

## 按池归类

按 `BaseGacha.content[1]` 实际挂载的文本和卡池字段分类。概率窗直接渲染该行的文案，以同一配置的展示行读取角色及 UP 标记。特定与典藏都可能是 `BaseGacha.type=2`，仅用这个值不能分辨。对 `BaseGacha` 的 101 行逐项核对了引用的 `BaseGachaBottomUp`、`BaseGachaBottomPool` 和对应档位。101 指 134405 配置中的池数，实际可见池由快照的 `openList` 决定。 [概率窗的文案和名单](game-source-134405/LotteryProbabilityWindow.lua#L16) · [池表首行](game-source-134405/BaseGacha.lua#L2) · [池表末行](game-source-134405/BaseGacha.lua#L4626) · [开池协议](../build/protocol-current.proto#L5377)

| 池与适用范围 | 可确认证据 | 新结算的缺口 |
| --- | --- | --- |
| 启程 `24000001`，模式 `24001012` | 基础档权重为 200、1000、3000、5800。配置每次十抽，最多三次，底表只有 10 抽档。公示每十抽至少一名四星或五星，30 抽后可自选一名五星。 | 四个档组的出货分配未知。无 61–70 抽公示或软保底表引用。30 抽自选的 `GetGachaExtraReq` 是独立领奖请求。 [池表](game-source-134405/BaseGacha.lua#L2) · [模式表](game-source-134405/BaseGachaMode.lua#L2) · [底表](game-source-134405/BaseGachaBottomPool.lua#L2) · [公示](game-source-134405/BaseWord_cn.lua#L49010) · [原自选请求](game-source-134405/LotteryService.lua#L116) |
| 常驻 `24000002`，模式 `24001021/22` | 五星 2%、第 61–69 抽递增、第 70 抽必出、五星后回到 2%、常驻内五星累计共享，另有每十抽至少四星义务。硬保底计数组 3、4，软表标识 101。 | 无 UP。五星档展示 47 人，四星档 30 人。普通、软硬保底都缺各组分配。 [池表](game-source-134405/BaseGacha.lua#L47) · [软表](game-source-134405/BaseGachaBottomUp.lua#L2) · [底表](game-source-134405/BaseGachaBottomPool.lua#L11) · [常驻公示](game-source-134405/BaseWord_cn.lua#L49026) |
| 特定 83 池，`24000003–24000101` 中除下列 16 个典藏池外的全部 | 特定同类五星累计、软率继承和跨类隔离，五星/十抽义务同上。硬计数组 11、12，软表标识 201，`bottom_main_type=1`、`bottom_main=2`。当期五星 UP 单人标记，13 池另有四星 UP。部分池的标题包含 80614057 的入常驻说明，卡表与公告仍须按当期读取。 | 五星的非 UP 组有多卡，四星无标记或非 UP 组有多卡，低星也有多卡。UP 50%/歪后保证和单组成员身份都无法补足完整抽样。 [特定例](game-source-134405/BaseGacha.lua#L178) · [短文案例](game-source-134405/BaseGacha.lua#L800) · [软表](game-source-134405/BaseGachaBottomUp.lua#L53) · [底表](game-source-134405/BaseGachaBottomPool.lua#L65) · [特定公示](game-source-134405/BaseWord_cn.lua#L49046) |
| 典藏 16 池，`24000013/21/22/31/32/33/54/55/56/57/74/75/76/77/78/79`，斜线后为同前缀池号末两位 | 典藏同类五星累计、软率继承，与常驻和特定隔离。硬计数组 21、22，软表标识 301，`bottom_main_type=2`、`bottom_main=2`。当期五星 UP 单人标记，13、57 两池另有四星 UP。 | 与特定相同的出货缺口。典藏的单独公示说明当期 UP 五星典藏角色结束后不会加入常驻。 [典藏例](game-source-134405/BaseGacha.lua#L546) · [软表](game-source-134405/BaseGachaBottomUp.lua#L189) · [底表](game-source-134405/BaseGachaBottomPool.lua#L209) · [典藏公示](game-source-134405/BaseWord_cn.lua#L49074) |

历史归档的 `GetGachaInfoRsp.pb` 可按协议解出 101 个重复 `GachaPoolShow`，其中 100 个带 `floorMax`、84 个带 `floorCount`，没有编码字段 `isReach`。该快照的开池表仅列 24000002（无限期）、24000092、24000093（有结束时间）。后两池均挂特定公示和五星单人 UP，四星标记为零。这里的开池表来自历史快照，当前时间的开池结论仍取决于快照的时间戳。快照展示字段既不能推回完整的四星计数，也不能补出当前原服的五星 UP 保证状态。 [本地归档种子](../build/device-offline-seed-extended/GetGachaInfoRsp.pb) · [归档导入项](../tools/archive_seed.py#L28) · [快照协议](../build/protocol-current.proto#L5364) · [24000092](game-source-134405/BaseGacha.lua#L4212) · [24000093](game-source-134405/BaseGacha.lua#L4258)

## 可以精确校验的结果

- **五星边际率。** 对挂有相应 61–70 公示的池，令 `n` 为连续没有五星之后的下一抽序号。基础五星率为 200/10000。第 61–69 抽依次为 700、1200、1700、2200、2700、3200、3700、4200、4700 个万分点，第 70 抽必出五星。获得五星后恢复基础档。第 61 抽当前无硬保底时的实际代码概率是 `700/10500≈6.67%`，因为增量也加了总权重。原软表第 70 项加 9850，单纯套用固定分母会得到 10050/10000，此处应以已有明确硬保底义务的 100% 为验收值。概率页的 2.73% 与 15.4% 标作综合概率，不能当作任一抽的分配值。只确认合计剩下多少非五星概率，无法按公示把该质量分给四、三、其余档。 [软表精确数值](game-source-134405/BaseGachaBottomUp.lua#L2) · [常驻文本](game-source-134405/BaseWord_cn.lua#L49026) · [特定文本](game-source-134405/BaseWord_cn.lua#L49046) · [典藏文本](game-source-134405/BaseWord_cn.lua#L49074) · [档位标题](game-source-134405/BaseWord_cn.lua#L48941) · [现有抽样](../patches/lua/OfflineGacha.lua#L754)
- **四星与五星 UP。** 仅在所挂公示包含 80614055 或 80614065 且该星级有明确 UP 标记时使用公示条件份额。无五星 UP 保证时，五星 UP 组在五星档内占 50%，先前五星歪后下一张五星为当期 UP。明确有四星 UP 的池，四星 UP 组在四星档内占 50%，属于四星条件份额。未见把五星歪保规则套给四星的文案。组内只有一个标记角色时，该角色拥有这个条件份额，其他角色的各自份额仍缺证据。24000005 的 10000151 目前在 18 名四星中被按均分抽取，条件份额为 `1/18≈5.56%`。 [原 UP 文本](game-source-134405/BaseWord_cn.lua#L49062) · [典藏 UP 文本](game-source-134405/BaseWord_cn.lua#L49090) · [原 UP 标记词](game-source-134405/BaseWord_cn.lua#L48957) · [24000005 标记与名单](game-source-134405/BaseGacha.lua#L201) · [10000151 星级](game-source-134405/BaseCard.lua#L7284) · [现有忽略四星标记的代码](../patches/lua/OfflineGacha.lua#L273) · [五星专用分支](../patches/lua/OfflineGacha.lua#L788)
- **按原界面的标记语义校验。** 四星用 `content[6]` 与 `content[7]` 同位置配对，短标记行的未提供位置显示为无 UP，例如 24000003 的 `"0"`。五星取 `content[3]/[4]`，本批的当期单人五星标记与 `main_card_ids` 一致。最低展示档含二星和一星，例如常驻名单内的 10000101 实际 `star=1`，不能用档位顺序反推每张卡的星级或继续拆分 58%。 [四星标记位置](game-source-134405/LotteryProbabilityWindow.lua#L46) · [短行展示](game-source-134405/LotteryProbabilityWindow.lua#L109) · [五星标记位置](game-source-134405/LotteryProbabilityWindow.lua#L131) · [特定无四星标记例](game-source-134405/BaseGacha.lua#L108) · [常驻最低展示档](game-source-134405/BaseGacha.lua#L74) · [10000101 星级](game-source-134405/BaseCard.lua#L18)
- **两个保底义务。** 含 70 的公示明确达到上限要出五星，恰好同次命中十抽义务时，五星满足两条公开的结果下限。十抽义务还要求至少一个四星或五星。底表显示阈值、档引用、priority 1 与 2、各计数组；它没有定义独立的四星计数初值、跨单抽与十抽的位序、达标后各计数怎样消耗，或第 61–69 抽同次碰上十抽保底时的精确联合分配。现有先取一个强制档、同档或更高档即清零的转移仍只是本地建模。软表 `bottom_type` 是另一组数值 101/201/301，现有通过档引用配到硬计数，字段名相同不足以证明原服内部状态完全等同。 [十抽公示](game-source-134405/BaseWord_cn.lua#L49042) · [硬保底配置](game-source-134405/BaseGachaBottomPool.lua#L11) · [软表配置](game-source-134405/BaseGachaBottomUp.lua#L2) · [本地软表建模](../patches/lua/OfflineGacha.lua#L392) · [本地计数转移](../patches/lua/OfflineGacha.lua#L754)

四星 UP 逐池定位如下，其余 86 池无非零四星标记。所列的每一行是 80614005 的位置，前一行同位置给出角色。

| 特定池 | 四星 UP | 特定池 | 四星 UP |
| --- | --- | --- | --- |
| [24000005](game-source-134405/BaseGacha.lua#L207) | 10000151 | [24000007](game-source-134405/BaseGacha.lua#L299) | 10000139 |
| [24000009](game-source-134405/BaseGacha.lua#L391) | 10000182 | [24000011](game-source-134405/BaseGacha.lua#L483) | 10000159 |
| [24000015](game-source-134405/BaseGacha.lua#L669) | 10000196 | [24000016](game-source-134405/BaseGacha.lua#L715) | 10000128 |
| [24000023](game-source-134405/BaseGacha.lua#L1041) | 10000191 | [24000027](game-source-134405/BaseGacha.lua#L1225) | 10000112 |
| [24000038](game-source-134405/BaseGacha.lua#L1737) | 10000178 | [24000042](game-source-134405/BaseGacha.lua#L1921) | 10000208 |
| [24000046](game-source-134405/BaseGacha.lua#L2105) | 10000193 | [24000050](game-source-134405/BaseGacha.lua#L2289) | 10000106 |
| [24000058](game-source-134405/BaseGacha.lua#L2665) | 10000213 | | |

| 典藏池 | 四星 UP |
| --- | --- |
| [24000013](game-source-134405/BaseGacha.lua#L575) | 10000196 |
| [24000057](game-source-134405/BaseGacha.lua#L2617) | 10000213 |

## 必须暂挂的新出卡分支

| 分支 | 证据缺口与影响 |
| --- | --- |
| 常驻、启程全部星档，所有池的三/其余档，特定和典藏的非 UP 档或组 | `drop_pool` 给档 ID 与档权重，`content` 是原窗口展示名单。两者都没有 225… 组内成员权重和抽样规则。生产 `rng(#tier.cards)` 和 `rng(#model.up.nonUp)` 假设均分。哪怕仅选第 70 抽常驻，也要在 47 名五星中决定具体角色。 [原常驻权重及名单](game-source-134405/BaseGacha.lua#L57) · [原概率 UI](game-source-134405/LotteryProbabilityWindow.lua#L58) · [离线选卡](../patches/lua/OfflineGacha.lua#L788) |
| 特定、典藏的单人 UP 命中与五星歪后保证 | 公示能确定组和承诺，无法用档内抽样之后只提交确定 UP 的方式绕过未知分支。那会把成功请求的出货构成改成只有已知分支，或者重试可筛选掉其余结果。即使遇到表面上的 `69/70` 和 `isReach=true`，仍需可信且匹配该池的内部计数、重叠保底如何消费、结算后正确状态和新卡或重复转换数据。当前本地初始化只合并可见 `floorCount` 到本地硬计数，用空表加按需默认零构建 `targetCount`，并没有按 `isReach` 恢复；公开保证不足以认证这类整笔交易。 [公开保证](game-source-134405/BaseWord_cn.lua#L49062) · [快照与内部结构字段](../build/protocol-current.proto#L4317) · [快照展示字段](../build/protocol-current.proto#L5364) · [本地种子转换](../patches/lua/OfflineGacha.lua#L563) · [本地初值](../patches/lua/OfflineGacha.lua#L637) |
| 首次持有或重复出卡 | 两套原卡册的 18 张低等级卡可复算 19 项下发属性及战力。现有 `createCard` 用完整的 43 键计算表构造新卡，原招募首次回包、默认时装获得时点、专属字段和联动仍缺原服前后证据。重复卡转换配置可见，现有抽卡按 `grade_max` 分支，原物品提示还有独立的材料持有量阈值。已有单份自选转换的证据适用于自选，尚缺直接证据覆盖原招募的重复转换与十连内同卡先新后重的效果。 [角色初态复核](codex-card-initial-state-evidence.md#L10) · [现有卡档构造](../patches/lua/OfflineGacha.lua#L819) · [现有重复转换](../patches/lua/OfflineGacha.lua#L876) · [原物品提示](game-source-134405/ItemTipsWindow.lua#L845) |
| 十抽、免费次数、混合票券补齐 | 这些方式最终都进入同一循环，从档位到发卡、历史、日限、免费次数和回包保底更新在同一个事务内。有任意一步未知就保留整笔事务边界。启程/限定的十连不能拆出已知结果单独落盘，免费抽也会改计数、库存或卡册。 [模式成本配置](game-source-134405/BaseGachaMode.lua#L2) · [免费来源和扣费计划](../patches/lua/OfflineGacha.lua#L713) · [完整结算写入](../patches/lua/OfflineGacha.lua#L1093) |
| 阶梯、活动、臻选、启程自选与兑换 | 同文件的词表还有阶梯、活动等说明，配置中的 101 池只有上表四种标题挂载。原 UI 通过 `actId` 切换独立的 `DoActGachaReq`，还有独立选池、自选领取、兑换请求。普通招募边界不覆盖这些操作。 [额外招募词条](game-source-134405/BaseWord_cn.lua#L49102) · [活动分流](game-source-134405/LotteryWindow.lua#L280) · [原独立接口](game-source-134405/LotteryService.lua#L87) · [活动招募协议](../build/protocol-current.proto#L5401) |

## 入口、回执与读兼容

1. **保留已有事务查验顺序。** 真正入口是原 `LotteryService.DoGachaReq` → `Net.Send` → Bootstrap 中已注册的 gacha handler，线上形状只有 `gachaMode`。保持现有按存档槽、`gacha:DoGachaReq:<session>:<sequence>` 的查验。同键成功回执优先返回已持久化的 `result`，不依赖现在是否仍开池、概率规则是否已改或池模型是否能构建。在新事务 mutator 内才暂挂，避免目前 `requireModel` 在事务外提前拦截。可沿用章节领奖的结构化抛错、事务外转换做法，或在相同键上只读查回执后返回暂挂。避免从 mutator 正常返回暂挂表，旧事务层会把任何正常返回值作为成功结果保存。无匹配回执时在构造或变更抽卡状态、校正日界、排扣费计划、推进 RNG 与发卡之前结束。 [原请求](game-source-134405/LotteryService.lua#L26) · [RPC 协议](../build/protocol-current.proto#L5387) · [注册](../patches/lua/OfflineBootstrap.lua#L579) · [原事务键](../patches/lua/OfflineGacha.lua#L1024) · [当前模型验证位置](../patches/lua/OfflineGacha.lua#L1069) · [基线事务提交](../patches/lua/OfflineProfile.lua#L247) · [章节暂挂范例](../patches/lua/OfflineChapterRewards.lua#L103)
2. **外层也要零写。** Bootstrap 在多数 handler 之前调用 `energy.sync_time()`，到恢复点或日界可独立保存。因此 `DoGachaReq` 的暂挂与重放、只读 `GetGachaInfoReq` 与 `GetGachaRecordsReq` 都应避开这一预处理。沿用现有 `_offlineDisabledReason` 与原回包号 110502、原 sequence、非零 retCode。具体提示可用“招募分配待核对，暂挂”，原窗口仍能看概率和历史。暂挂不进入成功回包、物品刷新、新卡通知或原抽卡演出。不可用 `retCode=0,drops={}` 表示暂挂。 [体力预处理](../patches/lua/OfflineBootstrap.lua#L684) · [同步可能写档](../patches/lua/OfflineEnergy.lua#L444) · [非成功回包和分支](../patches/lua/OfflineBootstrap.lua#L698) · [封包契约](../patches/lua/OfflineBootstrap.lua#L739) · [原客户端成功分支](game-source-134405/Net.lua#L43) · [原抽卡动画入口](game-source-134405/LotteryService.lua#L68)
3. **保留历史状态及原始响应。** 不重算已有 `floors/targetCount`，保留本地模拟标识、RNG 计数、已拥有卡和默认时装、物品、`gachaInfo`、记录、归档与已经保存的 `processed_transactions`，让旧记录仍显示原时间、卡号、UID、顺序。招募记录在原 UI 用 `bottom_main_type or poolId` 查询，实际记录内的 `poolId` 仍表示当时的真实池号。读池按当前优先级取归档或本地存档，允许合法空快照；历史池不靠迁移重新开放。旧成功回执只在原槽和事务键内重放，应用启动时会分配新 `transactionSession`。若重放旧首次获得结果，通过现有 UID 检查只补尚未进入内存的卡缓存，不再发卡、补物资或更新档。 [本地记录结构](../patches/lua/OfflineGacha.lua#L920) · [记录查询](../patches/lua/OfflineGacha.lua#L1132) · [原记录键](game-source-134405/LotteryWindow.lua#L517) · [归档与本地优先级](../patches/lua/OfflineBootstrap.lua#L222) · [合法空池](../patches/lua/OfflineBootstrap.lua#L454) · [会话编号](../patches/lua/OfflineBootstrap.lua#L117) · [缓存通知去重](../patches/lua/OfflineBootstrap.lua#L633)
4. **把出处与执行状态分开。** 当前修改面可限于 gacha handler、Bootstrap 预处理与提示、原接口验收以及覆盖台账。公示数学可写成无副作用的验收规则或测试预期，仍由原配置页面渲染。若保留旧抽样作为研究参照，默认原客户端路径必须无法用它支付或出卡。旧的“离线本地模拟抽卡，非服务器结果”首次读池提示应更新为实际状态。覆盖应显示 `DoGachaReq` 新出卡暂挂、旧回执可读，历史记录和读池另计。 [现有首次读池提示](../patches/lua/OfflineBootstrap.lua#L615) · [现有本地模拟定义](../patches/lua/OfflineGacha.lua#L1) · [覆盖台账抽卡入口](codex-rpc-coverage-current.json#L855)

## 建议验收点

- **数学与卡池证据。** 直接验证分母 10000 时第 60/61/62/69/70 抽相应阈值 200/700/1200/4700/10000，验证五星后回到基础率。对 24000005 与 24000013 校验四星单人标记分组及 5000/10000 条件份额，对 24000003 与 24000092 校验无四星 UP。按原公示验证特定与典藏同类继承、跨类隔离的义务，保持四星与多保底重叠的具体转移待证。 [公示源](game-source-134405/BaseWord_cn.lua#L49026) · [四星标记解析](game-source-134405/LotteryProbabilityWindow.lua#L46)
- **新请求零写。** 用有券、有替代货币、有免费次数的隔离档，分别覆盖常驻单抽和十抽、特定与典藏、启程十抽、显示接近 70 抽并标出 UP 保证的夹具。以 RNG 和落盘调用计数为零、前后存档及备份字节相同、revision 与回执数相同为条件。在 wire 测试设置已经跨日或到达体力恢复点，验证外层也零写，回包仍为原消息与原序号的非零状态。原 UI 验收应检查提示稳定帧完整、按钮能再操作、无扣费和无抽卡演出。 [预处理写风险](../patches/lua/OfflineBootstrap.lua#L684) · [成功后才同步新卡](../patches/lua/OfflineBootstrap.lua#L698) · [现有零写断言形式](../tests/lua/offline_chapter_rewards_test.lua#L56)
- **历史重放与查询。** 使用预存有确切成功回执的夹具，覆盖同槽同会话同序号、同槽重读、不同会话或不同槽同序号、同池已关闭。对前两者按原值回放并校验零写，当前槽与会话不匹配时按新请求暂挂。对缓存已有或缺失的旧新卡分别验证 UID 通知去重与纯缓存补齐。保留历史记录的池号、分组、时间和顺序，验证归档池、本地脏快照、合法空池三类结果零写，并实点原概率页和原招募记录入口。 [旧抽卡重放测试](../tests/lua/offline_gacha_test.lua#L989) · [旧记录读取测试](../tests/lua/offline_gacha_test.lua#L1041) · [原记录与概率入口](game-source-134405/LotteryWindow.lua#L517)

集中复核所需的证据是与卡池版本匹配的 225… 分配表及抽样语义、软档剩余概率的改配规则、四星计数及交叠保底的状态转移，还有原招募首次/重复获得的前后回包和更新通知。上述完成前，公示可证明的概率只给出组边际与结果约束。当前工作为静态取证与精确计算，未修改实现，未验收设备，也未产生新招募。
