# 主线章节奖励事务

继续既有阶段3/4的数据和协议兼容工作，主代理独立做设备验收；本任务只完成一个有明确配置来源的章节奖励事务。基线 ae95c8b1cbe98774f0325e7f05c2ebc50485b06b，背包223测试及独立复审Approved。用户要求“保持原版要求，缺证据的分支暂挂，最后集中核对”，不得编造普通战斗掉落、随机池或塔章进度。

工程 <WORKSPACE>/starfall-offline，分支 codex/full-offline-continuation。先读 outputs/codex-battle-progress-contracts.md 中 FetchSceneChapterRewardReq、掉落来源和样例；对照原 BaseChapter、AdventureMgr.GetNextRewardedChapter、PlotRewardWindow、AdventureData.SaveRewardedChapter、AdventureService.FetchSceneChapterRewardRsp 与多行 build/protocol-current.proto，不按请求名推字段。

实现文件 patches/lua/OfflineChapterRewards.lua、相应tests/lua/offline_chapter_rewards_test.lua与pytest包装；最小修改offline.lua、OfflineBootstrap.lua、tools/rpc_coverage.py及接入/覆盖测试。若需复用普通永久物品奖励的验证/叠堆/UID分配，可从已审OfflineBag导出最小纯函数或移为职责清晰的共用工具，但不要复制整段物品发放逻辑或重构其它模块。不得修改设备、STATE、私有档、原APK或原资源。主代理使用不可变已审包验收，不会并行修改你的源码。

- [ ] FetchSceneChapterRewardReq(1506)字段sceneType/chapterId，成功返回sceneType/rewardedChapter/rewards(ItemTuple[])。仅支持有真实进度来源的主线sceneType1；其它场景作为明确有理由的partial分支暂挂，不能伪造塔或资源本已通关。
- [ ] 依原GetNextRewardedChapter按type1章ID排序定位下一个未领章节，不把尚未满足通关条件的章奖发放。chapter_reward_stage必须有主线成功进度依据；可结合原当前章进度语义，但不得把失败StageInfo、霜冻或其它场景索引当成主线胜利。不要只比较用户给出的chapterId数字大小而不核对原表/场景。
- [ ] 章奖按BaseChapter.chapter_reward的完整真实元组校验后发放，当前样例50000101对应50110109已通过：21000001+500、21000003+20000、21010001+10000。同一事务写库存、scene.rewardedChapter、sceneDirty/必要字段，不改变currentChapter/currentStage/编队/战斗首通奖励。原AdventureService/AdventureData和奖励消费者能直接处理，背包缓存在回包前同步。
- [ ] 统一settle_once键chapterReward:<Req>:<规范整数session>:<规范uint32sequence>。旧成功回执先于当前已领/材料条件验证，同会话重传不再发奖；新序号重复领取拒绝。跨新实例/重启/多档各自正确。64位uid/uin精确保留，外来/过期奖励堆不叠入，分配UID不碰撞，响应ItemTuple.count必须int32可编码；失败整笔零写档、零回执、零额外体力时间推进。
- [ ] 缺失配置或不支持的实体奖励/限期奖品不能发一部分再报错，沿用_offlineDisabledReason的具体提示与-1000；原source没有的服务端规则明确暂挂。无需新增支付、联机或排名行为。
- [ ] TDD：未通章末、成功后已进入下一章、重复旧序号/新序号、乱序章/错场景、终章currentStage0、已有rewardedChapter旧档、奖励任一项无效整笔回滚、64位与奖励归属/过期堆。用真实OfflineProfile与原配置/AdventureData/AdventureService消费者，Bootstrap原回包链与查询不回退原archive历史快照；避免仅用identity桩声称原生protobuf已验收。
- [ ] 运行聚焦后全量标准测试，沙箱Lua/MSYS/端口权限错误同命令提权重跑，独立build/pytest-chapter-rewards。更新台账：该RPC为partial直到其它场景完成，未注册模块不计接入。只提交所属源测试，不包含根STATE和其它未跟踪内容。

报告 outputs/codex-mainline-chapter-rewards-report.md，包含精确证据、支持/暂挂分支、RED/GREEN命令与结果、全量、文件、提交SHA和自审。返回状态/提交/一行测试/疑虑；主代理另交独立规格+质量审阅后才部署。
