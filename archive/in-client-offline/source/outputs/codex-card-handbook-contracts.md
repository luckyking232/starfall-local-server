# 134405 成员图鉴、关注和事迹 RPC 取证

已核对原客户端 Lua、多行协议、冻结配置、两组卡册及登录快照、一组已读快照和现有离线存档。四个写请求没有找到同版成功捕获。以下把客户端可见规则、离线状态一致性要求及仍需原服样本的行为分开记录。原快照只报告汇总。

## 图鉴成长与领奖入口

主城剧情按钮通过 `HOME_STORY` 入口检查，发送 `GetStoryListReq(0)`，在 `GetStoryMonsterListReq` 成功后打开 `StoryWindow`。选“成员”进入成员一览。顶部 `RewardBtn` 打开图鉴成长 `StoryCardStarWindow`，已拥有卡片上的同名 `RewardBtn` 执行图鉴领奖。原领取门槛扫描完整的 `ActorData.GetCardList()`，成员一览本身按手册配置的展示标记和时间筛选。 [主城入口](game-source-134405/HomeWindow.lua#L872) · [成员标签与成长入口](game-source-134405/StoryWindow.lua#L940)

## ActivateHandBookGrowReq

- **请求和响应**。`handBookGrowId:int32`，成功载荷 `ActivateHandBookGrowRsp.info:ActorInfo`。`CardService` 将 `info` 交给 `ActorData.SaveActorData` 整体替换，`Net` 先执行监听器，再运行按钮回调。回调重读新 `activeHandBookGrowId`，播放单点或跨组动画，刷新成长窗口和 STORY 红点。响应需要完整的当前账号信息。多行协议同时列 1145/101145 和 1420/101420，现有覆盖台账根据原客户端映射记 1420，离线入口已有名字解析。 [协议与领奖](../build/protocol-current.proto#L1849) · [实际映射台账](rpc-coverage.json#L71) · [监听器和领奖提示](game-source-134405/CardService.lua#L201) · [监听和回调顺序](game-source-134405/Net.lua#L72)
- **单次激活条件和代价有证**。可用星等于全持有卡的 `grade` 之和减已激活前缀的 `star_cost` 之和。进度 0 对应首个 `24040101`，已有进度沿当前配置 `next`。当前表 500 节点、100 组，每节点消耗 1 星，配置链末 `24050005`。次序前缀 1 点是攻击 +2，5 点是攻击 +2、防御 +1、生命 +24。星来自觉醒累计值，成本记于激活进度。有效单步仅更新账号 `activeHandBookGrowId`，星数显示和加成由该字段重算。库存、角色觉醒、基础卡属性和战力可原样保留。 [按钮、回调和两种请求](game-source-134405/StoryCardStarWindow.lua#L58) · [属性、花费和觉醒总星](game-source-134405/StoryCardStarWindow.lua#L153) · [首节点](game-source-134405/BaseCardHandBookGrow.lua#L2)
- **`0` 是“激活全部”**。按钮在支付当前节点后仍余星才弹确认，两个选项分别发 0 和下一节点，刚好用完直接发下一节点。原文案确认 0 的含义，也覆盖 proto3 省略零值的正常载荷。客户端展示规则可推断为消费可用星推进连续节点，原服跨组上限、最后节点前仍有余星的处理和对应成功载荷尚无样本。若要最小切入，可先兑现有证的正 ID 单步，0 分支等待核对。错误节点、跳点、退回、星不足、空余链和暂挂请求保持整档零写。 [弹窗原文案](game-source-134405/BaseWord_cn.lua#L5955)
- **属性消费与现有 Growth**。角色详情和升级当前值用 `CardInfo.attributes` 加徽章、印章、图鉴和属性物品，升级预测则把 `handBookGrowId` 传给 `CalculatorCardAttr`。编队属性预览同样传该 ID，离线战斗已从 `profile.actor.activeHandBookGrowId` 放入 `actorLeft.handBookGrowId`，并把它给生命计算。原 `CardData` 对真人单位按累计配置叠加。双原服快照均为 `24041004`，41 卡觉醒合计 49，配置累计花费 49，对应攻击 +20、防御 +10、生命 +232。39 张无徽章卡的下发属性按权重复算战力均相等，显式加入图鉴三项后 0/39 相等。现有 `OfflineGrowth.recalcAttributes` 用空参数计算基础 `attributes`，加徽章算 `power`，这个分层与捕获相符。可补的链在激活响应到账号缓存和下游预览/战斗的传递，当前没有证据要求改写所有卡或改变 Growth 的基础属性计算。 [原计算器](game-source-134405/CardData.lua#L311) · [详情叠加](game-source-134405/CardDetailsWindow.lua#L381) · [升级预览参数](game-source-134405/CardLevelUpWindow.lua#L378) · [现有离线 Growth](../patches/lua/OfflineGrowth.lua#L169) · [战斗账号字段](../patches/lua/OfflineBattle.lua#L505)

## FetchHandBookRewardReq

- **全领、无参数**。持有成员卡按钮先检查卡册是否至少一条 `handBookReward == false`。成功时全局监听将 `rewards:ItemTuple[]` 交给 `GetItemTips.Show`，窗口回调用发起请求时取得的卡册表引用遍历持有卡并标记领取，调用 `ActorData.UpdateCard`，刷新已拥有列表和 STORY 红点。请求没有卡 ID、没有成本。已领卡仍显示于手册。原 `Net` 启用了 protobuf 默认字段值，实测捕获有 36 张的字段 19 为 true、5 张省略，后者解码为 false。存档兼容应保留既有 true，将旧档缺失按 false 读取。 [原按钮与客户端标记](game-source-134405/StoryWindow.lua#L723)
- **配置能判定普通奖项**。`BaseCardHandBook.first_reward` 按卡 ID 配置，全表 109 行均为物品类型 1、`21000001` 欧泊 ×20。原服捕获五张未领卡均有正常显示行，按配置合计 100 欧泊。这个金额是核算值，成功 RPC 的元组拆分、`uid` 和推送次序尚待样本。全表另有两行缺展示标记，捕获没有持有这两行。若旧存档出现未领卡无手册配置、隐藏或尚未开放，客户端按钮会因其他可见卡发起全领并抹平本地标志，原服对这类卡的奖项和标志尚需核对。普通路径可以按快照内所有未领、可验证的持有卡结算。出现歧义的混合请求暂挂整笔，避免成功回调提前把未证卡标成已领。 [角色手册配置](game-source-134405/BaseCardHandBook.lua#L2) · [两个无展示标记行](game-source-134405/BaseCardHandBook.lua#L464)
- **状态与消费**。将新增物品和所有本次领取标志放在同一事务内，确保 `itemsDirty` 和 `cardsDirty` 使后续登录读到本地结果。`rewards` 负责弹窗，物品余额走已有 `syncItemsCache`/`E_MSG_ITEM_CHANGE` 消费链。同一请求重放沿用首笔回执，换序号重复领取也不可新增物品。没有待领卡时没有已证的成功载荷，空领应保持零写并避免触发成功奖励弹窗。通用 `CardUpdateNotify` 可更新卡册并广播 CARD，但领取窗口自己做了标志写回。原服是否额外推送或怎样改卡册 syncKey 暂无捕获证据。 [离线库存同步](../patches/lua/OfflineBootstrap.lua#L174)

## SetCardFocusReq

- **成员列表关注**。主城“成员”打开 `CardListWindow`，进入关注编辑模式后点持有卡，发 `{cardId, focus}`，布尔量为期望状态；清空发 `{0,false}`。保存按钮只退出编辑。协议响应回显两字段，通用监听空实现，原单卡按钮回调自行取反、`ActorData.AddCard` 和刷新图标，清空回调刷新全卡。关注优先排序读 `CardInfo.focus`。与账号看板独立，后者由 `SetCardFashionShowReq` 写 `ActorInfo.showFashionIds/showFashionIndex`。 [原关注按钮](game-source-134405/CardListWindow.lua#L163) · [编辑、全清、保存](game-source-134405/CardListWindow.lua#L283) · [关注排序](game-source-134405/CardData.lua#L730) · [协议与看板字段](../build/protocol-current.proto#L1906) · [已有看板处理](../patches/lua/OfflineActor.lua#L285)
- **可验证的状态转换**。按已持有 `cardId` 赋布尔状态，0/false 清本账号卡册，变更时置 `cardsDirty`；0/true、负值、非持有卡和非布尔绕过输入零写。多张可分别置关注，客户端没有可见上限，也没有关注成本、领奖或属性重算。已有卡行遗漏的 `focus` 读作 false。对同状态和已清空重复保持 revision 不变，存档端始终按期望值赋值。单卡成功回调依赖旧值取反，因此提前向 UI 卡册广播新 `focus` 会导致按钮反向，需以原 `Net` 去重和回调次序验收。同版 41 卡原服快照全部省略 `focus`，精确服务端异常码、是否有隐藏上限和附带通知需要成功/失败样本。

## ClickCardStoryEventReportReq

- **读标集合及原入口**。请求 `infos[]` 项内有 `uin:int64, cardId:int32, eventIds:int32[]`，原发送者填写后两项，成功响应为空，回调更新 `CardMgr` 按卡事件集合和 CARD 红点。四类可见入口是成员列表点卡或离开列表上报默认 `BaseCard.fashion_id`，成员详情衣装页上报当前选择的 `BaseFashion.id`，展开已达 `quality` 门槛的故事段上报 `85010001` 至 `85010004`（按 `story_ids` 解锁层级映射），打开语音面板上报解锁且有红点的 `BaseCardSound.id`（突破、觉醒、时装条件）。衣装页会给列表中的未持有可预览时装绑定相同上报，时装可选集来自卡配置、已有时装以及从 `GetAllShowFashionRsp` 缓存中过滤到同一卡的展示时装。请求能跨卡、跨事件，同一卡用整数去重。 [关窗批量标记](game-source-134405/CardListWindow.lua#L529) · [衣装原回调](game-source-134405/CardClothesWindow.lua#L71) · [时装可选集](game-source-134405/CardMgr.lua#L96) · [故事段映射](game-source-134405/CardStoryWindow.lua#L98) · [语音上报](game-source-134405/CardStoryWindow.lua#L262) · [事件协议](../build/protocol-current.proto#L4890)
- **存档和回读**。`profiles/private/extended-134405862109014364/responses/0013_GetCardClickedStoryEventsReq.body.pb` 的 746 字节只读回包解包后，41 行均带本账号 `uin` 和合法持有 `cardId`，共 43 个事件且都能定位到 `BaseFashion`，其中一行有多个不同 ID。无故事、语音成功落库样本。归档已导入 `profile.infos`，离线读路由 `storyEventsDirty` 为真时返回该本地列表，原 `GetCardClickedStoryEventsRsp` 替换 `CardMgr.clickedStoryEventId`。归档 `merge_snapshots` 却按存档字段只检查 `infosDirty`，首次扩展迁移可能以旧快照回写，修改时须让读路由和导入共同识别脏标记。保留已有行/身份，补缺只取当前账号，拒绝显式外来账号且不得静默洗成自己。合法新事件只增集合，无奖项、属性和货币改动。空批、重复 ID 或完整重报保持零写。结构错误、外来账号及超出证据的配置组合不做部分合并。默认时装及客户端可达配置关系有据，未持有时装预览是否接受、故事/语音额外门槛或原服无效输入处理方式仍待捕获。 [事件缓存和去重](game-source-134405/CardMgr.lua#L245) · [本地读路由](../patches/lua/OfflineBootstrap.lua#L374) · [归档快照合并](../patches/lua/OfflineArchive.lua#L154)
- **原缓存异常需单独验收**。`CardMgr.SaveEventNewReq` 给 `CheckClicked` 传的是卡 ID 数组，正常回调按每个整数 ID 写缓存，故前置去重不可靠且服务层必须能接整批重复。`CardListWindow.ClearAllNew` 成功回调给单事件更新传的是整个 `eventIds` 数组，可能直到重拉快照仍存嵌套值。写盘只认协议里的整数；若验收要求原 UI 同会话即时收敛，需真实证明原缓存读回时机，不能用存档正确替代。同一阶段另有 `ClickStoryEventReportReq` 记剧情档案已读，卡事件不应写入那套存档。

## 幂等、回放和回归界线

统一使用会话加序号作为回执键，持久状态再提供业务去重。`settle_once` 对同键返回已有回执，首次调用只要 mutator 正常返回就会写入回执和 revision，连空变更也一样。零写分支须在进入会保存的事务之前识别。Bootstrap 还会在大多数 RPC 前独立同步体力时钟并可能写档，暂挂、非法、无变化和重放的零写回归应让体力存在待恢复/跨日条件，验证整条路由与回执状态。返回完整账号的响应要检查同会话排队和重放不会让旧应答覆盖新缓存。 [事务回执与写盘](../patches/lua/OfflineProfile.lua#L271) · [外层体力时钟](../patches/lua/OfflineBootstrap.lua#L679)

| 回归点 | 可观察结果 |
| --- | --- |
| 成长 0→首点、普通一步、跨组、终点和星不足 | 同一新进度出现在存档、响应账号缓存、窗口成本和角色详情；编队、战斗只加一次；升级后的卡册基础值和战力无图鉴重复记入。协议 0 走全激活语义，未证分支不推结果。 |
| 有新旧标志的领奖、重放、失败和再登录 | 余额按可核对 20×未领张数，只有成功后改标志；保持账号其他字段和卡册基础数值；领取标志与余额共同恢复，重放无新增收益。 |
| 同时关注两张、取消一张、取消不存在和全部清空 | 两种排序正确，恢复原窗口后、重新读卡册和重启后逐张一致；关注设置不改看板，关注和清空不改资产、属性或业务进度。 |
| 默认时装单报、列表退出批报、重复事件、已读回拉与迁移 | 以当前账号按卡归并、历史事件保留、无嵌套数组写盘、非法身份和重复无 revision；比较原 CARD 红点的同屏与重启状态。 |
