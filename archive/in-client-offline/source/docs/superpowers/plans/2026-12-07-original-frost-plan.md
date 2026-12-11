# 霜冻首关真实闭环实施计划

## 目标与边界

完成 `50190001`（霜甲巨兽·残影1）的原 UI 信息、编队、召唤门生存战、积分/引爆层数、目标奖励、事务重放与重启恢复。首关真实配置为 `sceneType=8`、`monster_group_list={50283001}`、召唤建筑 `13530011`、地图 `10807`、`limit_frame=5400`。

本段不把五关全部开放当成完成，不伪造胜利、积分、层数或章节奖励；不实现扫荡、完整后续关卡解锁/继承链和探索地图事件入口。主线首通、角色经验、主线场景不套用霜冻规则。

## 实施步骤

1. **独立霜冻状态与协议模块**
   - 新建 `patches/lua/OfflineFrost.lua`，使用 `profile.manorExploration.frostInfo` 和 `localSimulation=true`。
   - 从 `OfflineExploration.lua` 移出默认霜冻状态与 `BuffStageGetInfoReq`，修正旧默认五关全开的无进度状态为只开放首关；已有真实 score/targets/buffLayer 不清零。`isUnLock/openStages` 保持一致。
   - 返回完整 `chapterId/endStamp/stages/chapterTarget/buffList/openStages/highScore`。后续关只有满足真实 `pre` 与 `unlock_buff` 才加入开放列表，旧玩家本地排期不冒充官方时间证明。
   - 实现 `BuffStageRewardReq`：普通目标仅在完成状态 1 时可领取并改为状态 2；按 `BaseStageChallenge.reward` 发放真实物品，返回 `{rewards,stage,chapterTarget}`。章节目标 `1201` 只有五关积分都达到 3000 才可领，不能把未完成变成已领取。
   - 所有奖励走 `store.settle_once`，键包含 session、sequence、rewardStage、rewardId；普通物品使用真实 itemUid，未达成或重复领奖不新增物品。

2. **接入原战斗而不污染主线**
   - 在 `OfflineBootstrap.lua` 创建并注册 frost 模块，赋给 `battle.frost`，由 `GetFeatureScheduleReq` 返回真实 `buffStage`，接通原日程信息入口。
   - `OfflineBattle.PrepareBattleReq` 对 sceneType 8 调用 frost 准备接口，传入首关实际增益层数（首关为 0）及配置要求的 `initData.buffs`，保留真实编队、召唤建筑、地图、随机种子和备战 ID。
   - `OfflineBattle.ChallengeStageReq` 对 sceneType 8 调用 frost 结算接口，仍使用 `store.settle_battle(seqId)` 与 `battleResults` 幂等缓存。
   - 读取客户端实际上传的 `battleData.challengeResultData.score` 和 `buffList[stage.buff_add]`。胜利时更新最高分、本关积分、目标 `11:阈值` 状态与层数；失败保留未完成状态，不发目标奖励。写战斗记录/计数，但不写主线 `sceneInfos/passedStages/sceneDirty`，不增加角色经验，不套 `first_reward`。
   - 返回原 `ChallengeStageRsp` 需要的 `win/info/battleData` 等字段，使 `FrostDungeonMgr.OnBattleComplete` 能再次请求霜冻信息并显示变化。

3. **先写真实配置回归**
   - 新增 `tests/lua/offline_frost_test.lua` 和 `tests/test_offline_frost_lua.py`（项目已有测试体系）。
   - 覆盖：旧五关全开迁移；真实首关备战；积分 4999/5000 边界；目标状态 0→1→2；真实奖励物品；失败不发奖；未达成/错误目标拒绝；同 seqId 战斗重放与同 session+sequence 领奖重放；重启恢复；主线和角色经验不变。
   - 调整 `tests/lua/offline_exploration_test.lua`，将霜冻职责移到新模块测试；在 `offline_bootstrap_test.lua` 验证 `BuffStageGetInfoReq/BuffStageRewardReq/GetFeatureScheduleReq` 的实际接线。
   - 先运行得到“战斗结算缺失/奖励未实现”的预期失败，再实现，最后运行 `python -m pytest -q` 全量回归并更新 `outputs/rpc-coverage.json`（实际请求只应增加 `BuffStageRewardReq` 这一项覆盖）。

4. **隔离副本原 UI 验收与恢复**
   - 备份当前正式 `archive` 与正式 loader，在 `frost-research` 副本测试，不修改正式抽卡/资源/角色进度。
   - 经原霜冻信息窗口和首关详情进入 Formation，使用原快速上阵，实际进行 `50190001` 召唤门战斗，不直接生成胜利回包。记录真实 `PrepareBattleReq/ChallengeStageReq`、score、buffList、怪物组、地图及胜负。
   - 若胜利，进入原奖励页领取已达成目标，核对物品与状态，重放战斗和领奖请求并确认 revision/物品/目标不重复；正常冷启动验证恢复。若失败，保留真实失败结果，不伪造成功，再依据实际战斗调整编队策略。
   - 保存截图、真实回执和测试前后存档到 `outputs/`、`build/`。恢复正式 loader/存档槽，移除诊断脚本，比较正式档受保护字段，恢复 `uid=2000(shell)`，把完成范围、证据和仍未实现部分写入 `STATE.md`。

## 验收标准

- 新增专项和全量测试均通过。
- 原 UI 首关真实战斗、实际积分/层数、目标奖励及重放/重启有设备证据，不能只有协议单测或“开放”截图。
- 主线与正式存档不受测试影响；没有虚构官方概率、服务端字段、奖励或支付。
- 本段完成只标记“霜冻首关闭环”，其余霜冻关卡、扫荡、地图入口与潮汐继续保留在后续目标中。
