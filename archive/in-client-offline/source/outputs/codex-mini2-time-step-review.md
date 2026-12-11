# 规格符合度

- ✅ 符合规格。历史模式执行原开局后，从原控制器的 world upvalue 取得新实例。普通活动直接调用原开局。原加载器登记新增模块，求解器和原玩法资源沿用既有实现。[历史开局](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini2UI.lua:263) [普通路径](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini2UI.lua:296) [模块登记](<WORKSPACE>/starfall-offline/patches/offline.lua:37)
- ✅ 1 ms 门槛、实例累计、零和非法输入防御、重复安装幂等均符合简报。无积攒的普通步长原样传入，保留接收者、额外实参和返回值。连续微步测试验证逐帧守恒界限、持续推进和两个实例各自的余量。[物理包装](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini2Physics.lua:5) [微步守恒](<WORKSPACE>/starfall-offline/tests/lua/mini2_physics_replay.lua:97)
- ✅ 冻结原物理重放原坏帧和下一帧出界。修正轨迹与原求解器接受同一合并步长的参考轨迹相等。四种普通步长分别对照 120 步的 IEEE 步长字节、刚体和接触快照。原窗口事务覆盖同一实例暂停续局、关局释放和再次开局。[坏帧重放](<WORKSPACE>/starfall-offline/tests/lua/mini2_physics_replay.lua:184) [修正与普通轨迹](<WORKSPACE>/starfall-offline/tests/lua/mini2_physics_replay.lua:196) [原窗口生命周期](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini2_test.lua:591)
- ⚠ 主控需在不可变设备包确认新模块随包，记录原 Unity dt 和守恒归并后的求解入口实参，实玩核验堆叠、自然结束、真实领奖与冷启。Unity 极小供时成因仍未知。第三局、零分和提前退出结算及原服跨日仍待原证据。[验证边界](<WORKSPACE>/starfall-offline/outputs/codex-mini2-time-step-report.md:32)
- ⚠ 117 项聚焦、373 项全量和 14 项字节码回转来自实现者报告。本次按固定包只读复核，未重跑套件或操作设备。[实现者验证](<WORKSPACE>/starfall-offline/outputs/codex-mini2-time-step-report.md:26)

# 优点

- 安装接线保留已有请求和积分归属。新增物理锚点先于 staged hooks 提交验证，缺失路径有回滚回归。普通活动宿主回归验证原控制器向步进替身转发 10 µs 输入。[提前验证](<WORKSPACE>/starfall-offline/patches/lua/OfflineHistoricalMini2UI.lua:263) [失败回滚](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini2_test.lua:292) [普通路径回归](<WORKSPACE>/starfall-offline/tests/lua/offline_historical_mini2_test.lua:502)
- 聚焦核对开局注册与安装之间的时序。原 StartGame 同步调用控制器，原控制器初始化同一 upvalue 中的新 World。更新注册仅保存回调，因此开局返回后安装发生在该实例首次步进之前。原暂停分支停止步进，原 Release 清空 world。[原窗口开局](<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2MiniGameWindow.lua:247) [原对象和回调](<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:500) [原更新注册](<WORKSPACE>/starfall-offline/outputs/game-source-134405/UpdateManager.lua:6) [回调保存](<WORKSPACE>/starfall-offline/outputs/game-source-134405/Handler.lua:59) [暂停步进](<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:380) [释放](<WORKSPACE>/starfall-offline/outputs/game-source-134405/Activity2_MiniGameController.lua:510)

# 问题

## Critical

无。

## Important

无。

## Minor

- 冻结字节码回归依赖同级研究导出目录的 unluac 和 XL 的 opcode 映射。缺少任一输入会使常规 pytest 将两项真实物理用例标为 skip。后续固定包验收应从测试摘要确认两项实际执行。[冻结依赖与跳过条件](<WORKSPACE>/starfall-offline/tests/test_offline_historical_mini2_lua.py:28)

# 评估

**任务质量** Approved。历史 World 实例上的局部调度满足步长与生命周期要求，两帧坏轨迹和四组正常轨迹均有原求解器级回归。
