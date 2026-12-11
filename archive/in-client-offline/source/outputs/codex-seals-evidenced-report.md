# 离线印章已证事务实施报告

分支 `codex/full-offline-continuation`。基线 `e154a348fc0a9512a2d60a06797e8e392ade8cdd`，初始实施 `dffdb5b08ebe806a9902345a1923b511bff0307a`，当前提交 `9332ac631cfeaf30ce068d8481a2444381ce17e7` 包含独立初审提出的三项修复及对应回归。设备和原窗口的交互验收由主代理继续执行。

## 原版证据与当前接入

| 行为 | 当前处理与证据 |
| --- | --- |
| 职业行读取 | 归档实查确认职业 `1/2/4/5` 四行均为空小印章，`bigSealLevel/bigSealQuality/bigSealAddUpLevel` 为 `0/0/0`。缺行及缺字段按该形状补齐，保留已有值和附加字段。加载器和 Bootstrap 已注册 `OfflineSeals`，查询返回四行完整 `SealWearInfo`。 [证据汇总](codex-seal-bag-contracts.md) · [协议](../build/protocol-current.proto#L8190) · [职业表](game-source-134405/BaseSealJob.lua#L2) · [实现](../patches/lua/OfflineSeals.lua#L317) |
| 小印章穿卸 | `WearSealReq` 按职业替换完整 `sealIds`，使用 `BaseSealJob.holes`、`BaseSeal.job/attr_type` 与 `BaseItem.type=16` 校验职业、孔位和持有的未过期正库存。卸下支持实际 ID 与 `0` 全卸。穿卸只更新穿戴引用并标记 `sealWearDirty`，原 `SealService` 从 `wearInfo` 换入 `SealData`。 [原发送端](game-source-134405/SealMgr.lua#L16) · [原回包消费者](game-source-134405/SealService.lua#L12) · [实现](../patches/lua/OfflineSeals.lua#L184) |
| 保证成功的合成 | 按 `cost_seal/cost/next_seal_id/pro/cost_lucky/add_pro` 计算。全表静态核对 120 行、12 个满级、108 个可合成行每笔用 2 枚。36 行基础成功率 100%，其余 72 行在使用配置指定数量的幸运符后达 100%。`21171101` 两枚和金币 `1000` 得 `21171102` 一枚，`21171104` 每笔用一张 `21000023` 可从 90% 达到 100%。材料和货币按存档内现有顺序从可用堆扣除，保留部分堆的原 UID，扣空则移除。合成得到 `ItemTuple`，UID 对应实际获奖堆，仅合并入同 ID 的永久堆。已验证 64 位输入、产出 UID 和 UIN 在存档重启后精确保留。 [配置](game-source-134405/BaseSeal.lua#L2) · [幸运符](game-source-134405/BaseSeal.lua#L47) · [原请求与结果消费](game-source-134405/SealSynthesisWindow.lua#L674) · [协议](../build/protocol-current.proto#L3873) · [实现](../patches/lua/OfflineSeals.lua#L232) |
| 大印章升级 | 合法非零等级按经过的当前配置行累计成本。当前等级受当前品质上限与上一级品质的突破下限约束，目标也受当前品质上限限制。职业 1 从 1 到 3 实测扣金币和 `21000501` 各 1020，品质 1 在等级 15 的边界仍可以按该行成本升级。 [等级成本](game-source-134405/BaseSealBigLevelUp.lua#L3) · [原品质等级边界](game-source-134405/SealWindow.lua#L465) · [实现](../patches/lua/OfflineSeals.lua#L266) |
| 突破与增幅 | 达到当前品质上限且有下一配置行时按当前品质 `cost` 突破，等级保持不变。职业 2 在 15/0 突破用了金币 50000、`21000512` 10、`21000521` 50，职业 1 同条件的第一种材料为 `21000511`。增幅取当前档 `cost` 和 `level_condition`，职业 4 从 1 到 2 扣金币 12000、`21030501` 2、`21020005` 3。三种成长回包均给原消费者完整 `info`。 [职业 1 突破](game-source-134405/BaseSealBigQualityUp.lua#L2) · [职业 2 突破](game-source-134405/BaseSealBigQualityUp.lua#L137) · [职业 4 增幅](game-source-134405/BaseSealBigAddUp.lua#L195) · [原等级门槛](game-source-134405/SealWindow.lua#L695) · [原回包处理](game-source-134405/SealService.lua#L37) |
| 编队、详情与战斗 | 编队取 `SealData`，详情将印章属性单独相加。`PrepareBattleReq` 从同一持久职业行填 `actorLeft.allSealIds` 和 `sealBigAttrs` 后调用原 `CardData.CalculatorCardAttr`。测试验证职业 5 的 `21174301` 基础生命 320，增幅 1 档时小章贡献 352，装备后的生命与 Prepare 一致。其它职业的印章、敌方、怪物和建筑不获得该叠加。原角色基础属性和战力字段沿用现有数据来源。 [编队](game-source-134405/FormationWindow.lua#L2192) · [详情](game-source-134405/CardDetailsWindow.lua#L382) · [原属性公式](game-source-134405/CardData.lua#L494) · [战斗接入](../patches/lua/OfflineBattle.lua#L464) · [测试](../tests/lua/offline_native_prepare_test.lua#L61) |

## 事务与仍待取证的分支

所有改变行为通过 `OfflineProfile.settle_once` 落同一事务，回执键为 `seal:<Req>:<session>:<sequence>`。同会话重放及重开同存档会优先取回原回执。新会话使用当前状态独立执行，跨存档隔离。库存变更由 Bootstrap 更新 `ActorData` 并广播 `E_MSG_ITEM_CHANGE`，全量库存绕过旧归档。非法与不足路径无新回执或落盘。 [事务](../patches/lua/OfflineSeals.lua#L324) · [原存档原语](../patches/lua/OfflineProfile.lua#L247) · [库存缓存](../patches/lua/OfflineBootstrap.lua#L171)

- 库存按精确的 64 位 UIN 比较，显式归属其它账号的堆排除于穿戴资格、扣料扣币和奖品叠堆。`nil` 和 Proto3 标量的缺省 `0` 均兼容。外来职业行保留原有存档值，持有查询、穿戴、成长和 Prepare 只使用当前账号的行。两档均测试了各自材料结算及拒绝外来材料，并检查外来金币、奖品堆和职业行保持原值。 [物品协议](../build/protocol-current.proto#L3740) · [职业协议](../build/protocol-current.proto#L8190) · [实现](../patches/lua/OfflineSeals.lua#L20)
- 原客户端在 `ld("Seal")` 后发出首个穿戴查询。此时本地网络层为 `SealMgr.EquipSeal` 提供供单次请求构造时使用的职业行副本，原方法仍执行同孔替换。原 getter 在请求送出前恢复，构造异常也保留原 getter。成功 `WearSealRsp` 继续由原监听更新 `SealData`。实测原选择器仍列出一枚正库存过期印章，尝试替换会被后端拒绝，客户端装备、存档和 Prepare 的攻击加成一致为 25。合法替换需等原响应送达才共同变为 70。 [原加载与请求](game-source-134405/ActorMgr.lua#L104) · [选择器](game-source-134405/SealData.lua#L45) · [发送端](game-source-134405/SealMgr.lua#L16) · [外置接入](../patches/lua/OfflineBootstrap.lua#L760)
- 升级、突破、增幅共享当前品质合法区间验证。品质 1 的当前等级下限为品质 0 的配置上限 15，等级 1／品质 1 的升级、突破及等级 12／品质 1 的增幅请求都验证了零持久变更与零收费。 [原品质等级边界](game-source-134405/SealWindow.lua#L465) · [测试](../tests/lua/offline_seals_test.lua#L326)

- 合成总成功率低于 100% 时，原服随机来源、批次抽样和失败退还细节留待集中核对。
- 合成将耗尽某一已佩戴配置 ID 的最后一枚可用实例时，原服对这条穿戴引用的处理留待核对。若结算后仍有至少一枚可用实例，保证成功的合成可以正常结算。
- 大印章等级从 `0` 首次成长，以及已有非零等级而增幅从 `0` 首次成长，两者的原服开启与初值留待核对。用户实际归档的零值保留。
- 上述暂挂路径返回本地 `-1000`，由现有 `FloatTipsUtil.ShowWarnTips` 显示对应原因。测试确认无业务响应字段、事务、库存通知、体力刷新或成功回调。原合成与大印章窗口的私有等待标志在关闭时复位。大印章原长按手势会在请求前启动等级预览动效，暂挂错误到达后等级存档、属性及成功回调保持原状态。重新尝试需先关闭当前窗口，这部分交互待实机验收。 [Bootstrap](../patches/lua/OfflineBootstrap.lua#L663) · [原网络错误分发](game-source-134405/Net.lua#L76) · [合成关闭复位](game-source-134405/SealSynthesisWindow.lua#L817) · [原长按](game-source-134405/SealWindow.lua#L758) · [大印章关闭复位](game-source-134405/SealWindow.lua#L1061)

## 验证结果与台账

- 红灯由受控权限跑出 `9 failed, 19 passed`，失败对应尚未创建的事务模块、战斗字段未接入、Bootstrap 和加载器缺入口、台账将未合并的模块误记为已接入。随后两项边界红灯确认布尔值被误当默认、增幅档位越过 1000 后错误取到其它职业的配置，两项均已复测通过。
- 初审修复红灯分别复现跨存档错误扣料、本档接受外来堆、外来职业行进入读侧、品质下限外仍可升级，以及原穿戴在回包前污染缓存。测试传输层改为像 protobuf 一样对回包取独立副本后，旧 Bootstrap 仍在原 `SealMgr` 发送后立即出现提前缓存改写。新 Bootstrap 在原配置构造异常、过期项被拒绝和暂挂路径中保留原缓存与原 getter，只有原成功响应换入新状态。
- 复审聚焦回归 `31 passed in 3.27s`，含真实 `OfflineProfile`、原 `SealData/SealMgr/SealService`、原 `CardData`、Prepare、Bootstrap 分发与覆盖工具。完整 `python -B -m pytest -q --tb=short --basetemp build/pytest-seals-evidenced` 得 `209 passed in 63.50s`。普通沙箱运行 Lua 返回 WinError 623，聚焦和完整测试使用受控权限。
- 296 条客户端真实请求中 111 条有路由，107 条保留台账原 `implemented_local` 分类，4 条为 `implemented_partial`，185 条未接入。107 是覆盖工具的路由分类，无法代表所有历史模块完成玩法验收。印章共 7 条已接入，读取为历史路由迁移，新增 6 条中穿戴与卸下归为本轮完整实现，合成、升级、突破、增幅各自仍有暂挂分支。台账 SHA256 为 `e823a1286824b99c9dd88ac85fbda8088d43e66efbce770d0774141141902b87`。 [覆盖台账](rpc-coverage.json)
