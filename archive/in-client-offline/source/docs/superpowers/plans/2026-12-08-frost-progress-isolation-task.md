# 霜冻通关索引重启隔离回归任务

> 使用 systematic-debugging、TDD、subagent-driven-development 和 verification-before-completion，执行原霜冻计划的进度隔离要求。

工程 <WORKSPACE>/starfall-offline，分支 codex/full-offline-continuation。既有真实霜冻首胜 score=6088、buffLayer=57，四目标原 UI 实领/原请求重放/冷启均已验收，证据 outputs/offline-frost-codex-cold-report.txt。正式 archive 未参加测试。

现场发现：从 build/codex-resume-20261208/frost-before.json 到 frost-all-claimed.json，actor/cardList/sceneInfos/chapters/teams 均未变，但 passedStages 多了50190001。根因是 patches/lua/OfflineBattle.lua 的 initialize_profile 无条件把 stageInfos 中 hpPercent=10000 的所有场景写入通用 passedStages。OfflineFrost.challenge 自身不写此索引，重启初始化破坏了其原定隔离。

目标：霜冻胜利、失败、积分、目标、层数仅由其独立领域状态表示；重启不能把霜冻写入通用首通/主线索引。保留原主线、爬塔及其他现有通用战斗迁移语义，不能清空真正主线通关。

文件范围：patches/lua/OfflineBattle.lua、tests/lua/offline_frost_test.lua，必要时对应 general/battle 回归。不要改 OfflineActor/Bootstrap/loader/Profile、设备、私有档、STATE 或源配置。

- [ ] 使用现有真实配置与原战斗内核的霜冻胜利资料，在独立 store 中调用 initialize_profile，先写断言说明50190001不应进入通用 passedStages；同时已通关的真实主线50110307仍保留。观察正确的RED断言失败。
- [ ] 只在已确认归属霜冻的 stageInfo/配置分支排除通用回填；校正以前由此初始化迁移误写的霜冻索引项，保留其 stageInfo 和全部 frostInfo/回执/奖励。兼容字符串与整数数字键，不能误删同数字格式的普通关卡。
- [ ] 覆盖旧污染索引再次初始化、合法主线项、霜冻目标/层数/高分/领取状态及回执不变；已有场景与章节进度不变。不要为了测试新建与实现一模一样的mock逻辑。
- [ ] 聚焦 frost/battle/general/bootstrap 回归，再一次完整标准测试。沙箱Lua/MSYS/端口环境错误立即受控重跑。独立 build/pytest-frost-isolation 临时目录。
- [ ] 自审，仅提交所属源文件与测试，报告 outputs/codex-frost-isolation-report.md 列RED/GREEN、边界与SHA。设备冷启验证由主代理执行，不宣称整个霜冻或完整游戏完成。

边界：本任务不扩展霜冻后四关、扫荡或探索地图入口，也不臆造缺失玩法；这些仍在完整目标中逐项继续。
