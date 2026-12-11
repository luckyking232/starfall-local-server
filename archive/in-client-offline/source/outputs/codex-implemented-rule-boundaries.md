# 已接入玩法的原版规则核对

静态核对 134405 客户端源码、随包配置和当前离线请求处理器。已有本地抽卡按项目记录继续使用，原版明确公示的行为可以校准，缺证据的分配规则留待集中核对。以下核查没有运行设备、读取私档或改动实现。 [现行项目约定](../CORRECTIONS.md#L23)

## 1. 徽章升级在原版明确随机的节点固定取首项

原客户端按目标等级行的 `vice_type` 计数。三星徽章成长模型 `40004003` 在升到 2 级时新增一条、到 4 级时提升一条。原提示明确要求随机新增、随机提升。生产 `LevelupBadgeReq` 遍历时直接取首个未拥有的副属性，新增属性默认等级 0，提升时直接读 `viceAttributes[1]`。原面板消耗材料后会接收并显示这组实际属性，已穿戴的卡还会按它刷新属性和战力。 [原升级点击](game-source-134405/BadgeWindow.lua#L811) · [等级预览](game-source-134405/BadgeWindow.lua#L1048) · [随机文案](game-source-134405/BaseWord_cn.lua#L3002) · [等级配置](game-source-134405/BaseBadgeLevelUp.lua#L110) · [副属性候选](game-source-134405/BaseBadge.lua#L1313) · [生产选项](../patches/lua/OfflineBadges.lua#L408) · [事务与卡牌刷新](../patches/lua/OfflineBadges.lua#L674) · [原响应消费](game-source-134405/BadgeService.lua#L86)

继续按原表支撑不涉及副属性变化的升级。跨过 `vice_type=1/2` 的整笔请求先判定资格，再暂挂，保留材料、金币和徽章状态。新增或强化的精确抽选规则、权重解释与属性初始等级待核对。原预览在正好达到经验门槛处使用严格大于，离线结算使用大于等于，这个边界也缺原服结果样本。 [经验与金币处理](../patches/lua/OfflineBadges.lua#L641) · [原经验预览](game-source-134405/BadgeWindow.lua#L1055) · [既有徽章证据](codex-entity-reward-contracts.md#L17)

## 2. 抽卡软保底的分母改变了公示概率

常驻 `24000002` 的基础档位原配置为 `200/1000/3000/5800`，软保底表从第 61 抽起为五星档加 500，每抽继续加 500。原概率页明示前 60 抽未得五星后，第 61 抽五星率是 7%，此后每抽加 5 个百分点，最迟第 70 抽必得。特定与典藏也有对应公示。生产普通加权分支把增量同时计入分母，未命中任何硬保底时第 61 抽实际为 `700 / 10500 ≈ 6.67%`，与公示的 7% 有差；硬保底分支会先于该计算执行。原抽卡按钮走该结算并实际扣材料，结果写入角色和历史。 [常驻池档位](game-source-134405/BaseGacha.lua#L47) · [软保底表](game-source-134405/BaseGachaBottomUp.lua#L2) · [原公示](game-source-134405/BaseWord_cn.lua#L49026) · [特定与典藏公示](game-source-134405/BaseWord_cn.lua#L49046) · [原抽卡请求](game-source-134405/LotteryService.lua#L26) · [生产计算](../patches/lua/OfflineGacha.lua#L754) · [扣费与发卡](../patches/lua/OfflineGacha.lua#L1093)

继续以公示的五星边际概率及明确的 70 抽保底为验收条件。软保底增加的份额如何在各低星档间分配，以及十抽保底与同一抽的软保底如何合并，留在待核对项。具体单卡得率不能从档位权重或公示名单推出。

## 3. 四星 UP 在原页公示，离线只给五星档应用 UP

特定卡池 `24000005` 的第二档公示 18 名四星角色，其中 `10000151` 的位置标记为 UP，原概率窗读取 `content[6]/[7]` 显示标记。该池公示 UP 角色占所在星级概率的 50%，五星歪后下一个五星保证为当期 UP。生产代码只验证标记行存在并丢弃内容，`tierIndex == 1` 才走 UP 分支，四星档因此按名单均分，样例的四星 UP 条件份额是 `1/18 ≈ 5.56%`。公示 50% 和五星歪后保证已有证据，模块开头将 50% 描述成无证据的本地值，该说明需要以原公示为准。 [原池与 UP 标记](game-source-134405/BaseGacha.lua#L178) · [原角色星级](game-source-134405/BaseCard.lua#L7284) · [概率页第二档](game-source-134405/LotteryProbabilityWindow.lua#L46) · [原公示](game-source-134405/BaseWord_cn.lua#L49062) · [生产标记解析](../patches/lua/OfflineGacha.lua#L273) · [生产出卡](../patches/lua/OfflineGacha.lua#L788)

继续已有明确标识的本地抽卡。对公示使用这套说明且有明确 UP 标记的卡池，可验收相应星级的 UP 份额和明确的五星保证。各组内的隐藏单卡权重及多名 UP 的精细拆分留待核对，以后按卡池文案与配置逐类确认。

## 4. 抽卡公开保底与读快照都有可保留的边界

常驻、特定、典藏的对应公示覆盖五星重置至 2%、五星计数共享范围和每十抽至少一张四星或五星。硬保底表也给出阈值、引用档位、优先数值及 `bottom_type`，例如常驻为 70 与 10 次，特定示例使用另一组计数。生产按这些字段建模，按优先级取首个到阈值项，同级或更高档将本地计数清零，`floorCount/floorMax/isReach` 回到原招募页。公示能验证输出义务和明确的共享范围，精确的四星计数与多个保证同次触发的扣次细节仍缺完整证据。读取初始 `GetGachaInfoRsp` 可以复用存档或归档，首次读池有本地模拟提示，抽卡处理器才会写入真正的本地出卡。这些读出的快照和合法空池不能作为概率证明。 [常驻公示](game-source-134405/BaseWord_cn.lua#L49030) · [特定公示](game-source-134405/BaseWord_cn.lua#L49050) · [硬保底表](game-source-134405/BaseGachaBottomPool.lua#L11) · [计数更新](../patches/lua/OfflineGacha.lua#L809) · [原招募页](game-source-134405/LotteryWindow.lua#L46) · [池快照](../patches/lua/OfflineBootstrap.lua#L454) · [本地提示](../patches/lua/OfflineBootstrap.lua#L615)

保留配置和公示直接覆盖的行为，集中核对等价行为仍无法区分的计数细节。同样，`GetAllBadgesRsp` 读取原有实例或合法空列表不涉及徽章属性生成，可继续使用。 [徽章快照](../patches/lua/OfflineBootstrap.lua#L256)

## 5. 实验重建远征已占用原远征请求路由

启动时生产代码会初始化带 `localSimulation` 的远征，注册 `GetExpeditionInfoReq`，把场景 6 的编队、备战和结算交给它。它取四个主线章节各前三场普通战斗，映射成 `50900101–50900104`，给第二波换用后继普通关的怪物组，并以 30 天作为初始周期时间。原 `BaseExpedition` 引用 `50002001–50002004`、`50002101–50002104`，冻结版 `BaseChapter`、`BaseStage` 没找到这些章或对应类型 6 的关卡配置。`BaseExpeditionMap` 可核实两张地图和 4、6 人容量，地图表也含第 3 行，但这些数据不足以证明出场波次及怪物分配。原探索页的远征分类可请求该数据，窗口收到本地响应会加载章、关、进度和倒计时，首次请求有本地重建提示，之后没有持续提示。星数领奖窗口按原表门槛发送 `GetExpeditionRewardReq`，目前无本地处理器，原奖励表只有名称与星数门槛。 [生产启动及绑定](../patches/lua/OfflineBootstrap.lua#L112) · [场景 6 备战](../patches/lua/OfflineBattle.lua#L441) · [场景 6 结算](../patches/lua/OfflineBattle.lua#L662) · [实验关卡及其换波](../patches/lua/OfflineExpedition.lua#L89) · [周期初态](../patches/lua/OfflineExpedition.lua#L168) · [运行提示](../patches/lua/OfflineExpedition.lua#L465) · [原远征章引用](game-source-134405/BaseExpedition.lua#L2) · [原地图](game-source-134405/BaseExpeditionMap.lua#L2) · [原探索入口](game-source-134405/AbyssActivityWindow.lua#L1059) · [原窗口响应](game-source-134405/ExpeditionService.lua#L4) · [星数领奖入口](game-source-134405/ExpeditionRewardWindow.lua#L54) · [奖励表](game-source-134405/BaseExpeditionReward.lua#L2)

原版远征先暂挂。现有重建若保留，明确作为可单独进入的实验模式，继续使用自己的存档与原表已证的地图和容量。实验章、便捷开放和 30 天周期按实验设定列出。补证集中核对原章关和波次、轮换与星数、实际领奖回包。

## 6. 通用战斗会在有常规掉落配置时也结算为空

正常通用 `ChallengeStageReq` 在首胜将 `first_reward` 入库存，固定返回空 `itemDrops` 与 `activityDrops`，沿用 `bottomMissCount`。金币本 `50130101` 每次备战会消耗 10 点体力，首通表给 `21000002×1`，但还明确指向常规组 `22030101` 和活动组 `22130101`，详情显示金币 `21000003`。回到原战果页时只有实际回包里的掉落才能出现，因而该分支可消耗体力并正常结算，却始终给不出常规金币。`reward_show` 的四段只是展示类型、元组类型、ID 和提示类型，客户端配置未定位到这两个产出组。原 `50110102` 仅列首通奖及对应预览且没有两类掉落组，可作为保留空数组的已知样例。未开放活动时也允许活动列表为空。 [生产备战扣费](../patches/lua/OfflineBattle.lua#L505) · [生产首通与保底字段](../patches/lua/OfflineBattle.lua#L698) · [生产掉落回包](../patches/lua/OfflineBattle.lua#L767) · [原金币本](game-source-134405/BaseStage.lua#L20857) · [只列首通的主线](game-source-134405/BaseStage.lua#L43) · [原预览解析](game-source-134405/Util.lua#L613) · [战果展示](game-source-134405/BattleFinishWindow.lua#L547) · [既有掉落证据](codex-battle-progress-contracts.md#L41)

保留原表给出的固定首通奖与无掉落组的玩法。对主要收益依赖缺失掉落组的资源本，把产出列为暂挂，并在玩家消耗体力进场前说明限制。普通与活动掉落的数量、抽选、保底和倍率待原组表或独立回包样本。扫荡同样依赖真实产出证据。
