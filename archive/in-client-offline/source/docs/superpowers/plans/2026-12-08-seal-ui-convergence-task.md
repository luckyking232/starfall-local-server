# 原印章长按动画与回包的显示收敛

这是完整离线计划中原UI验收发现的兼容性缺陷修复。用户要求原版规则、素材、操作和手感保持，缺证规则暂挂，不能以快照或成功空包代替玩法。工程 <WORKSPACE>/starfall-offline，分支 codex/full-offline-continuation。任务基线由派遣消息指定。正式设备当前运行不可变9332ac6，与工作树独立；不操作设备或私有档。

先读 outputs/codex-seal-ui-timing-analysis.md，以及其中的原SealWindow/SealService/Net/MsgWaiter锚点。主代理已经补得真实APK探针：普通shell冷启PID45826、旧32回执重放全过；26→30原长按后cache30/ui30，luaHandle=true、nativeProgress=false/nativeAny=false、transition=false、wait=false，transitionDuration约0.3秒。此轮UI恰显示30，但证实悬空句柄。先前两轮分别stored/cache15而UI6、stored/cache26而UI15，后一轮已恢复裸生产Net排除探针扰动。只读探针 build/codex-resume-20261208/seals-tween-state-probe.lua；原Lua竞态模拟 build/codex-resume-20261208/seal-ui-timing-sim.lua。不要重复把公开FairyGUI master当冻结APK版本证明。

需求与边界：

- [ ] 先用未经修改的原SealWindow/SealService/SealData、真实原配置复现RED：连续长按中，旧transition完成回调刷新进度条、取消下一tween且其OnComplete不调用，Lua句柄滞留；后续成功回包更新缓存而最终显示/左属性落后。先有控制单步通过，再有确定性竞态失败，说明调度时间是构造交错的测试条件。不能只验证新适配器自己的假窗口。
- [ ] 增加最小离线兼容模块/装载钩子，原提取源码、资源及TextAsset哈希保护保持。每次真实成功及原动画完成有最终刷新需求，忙时合并登记；tween和原up transition全部空闲后，在回调栈外用原RefreshMainSealPanel与RefreshAttributeAdditions读取当前缓存收敛。消除悬空Lua句柄，只在有原生状态/已取消的确定依据时回收；不能通过UpdateInfo重置职业/子页，不能关窗重开掩盖问题。保留原声音、特效、进度tween和transition参数、手势trigger/interval、真实请求与经济事务。不要用每帧无条件重绘覆盖动画；待处理至多一条，活动结束后无永久轮询。
- [ ] 延迟回包与动画绑定窗口实例和选择代次。切职业、子页、隐藏/关闭、再次显示时，旧闭包不能修改新视图或触发旧职业弹窗/音效；旧响应仍由原Service保存正确职业数据。切换需要取消旧tween时先令旧闭包失效并清其Lua引用。普通单击升级、长按合并、多级回应、突破成功特效仍按原流程正常。原源当前只显示一个主印章子页，不能新增增幅入口。
- [ ] 将真实失败/暂挂通过原Net独立errorCallback转交当前请求，释放同一个请求的waitMsg，按缓存收敛原预览；不能调用成功回调/伪造成功通知。长按失败后结束该次触摸后续请求，下一次触摸重新从真实缓存建立目标。材料不足、首次0成长暂挂、切换后旧错误回调、关闭后回复均需覆盖，不得修改后端成长初值、成本、概率或旧事务回执。
- [ ] 最小修改文件：新patches/lua/OfflineSealUI.lua（若更好名称说明）、OfflineBootstrap.lua/patches/offline.lua的接入及相应测试。不得全局替换GTween、改变其它窗口时序或改原Net/Service文件；局部服务包装/upvalue适配必须限定真实原Seal模块，重复安装幂等，API能力不足要有明确诊断不能静默宣告成功。不改STATE、其它经济模块、APK或原资源。
- [ ] 测试覆盖真实原Lua消费者；单步、连续长按原竞态、抬手后才回应、回包与动画交错、切换职业/子页/关闭重开、突破、原拒绝不触成功、等待释放可下次操作、原Service数据正确、没有重复消费。使用可辨认的原生动画替身，GTween取消不调用OnComplete，transition重复Play有同步结束旧回调的语义。无忙时悬空句柄或最终stale显示，清理后没有待轮询/回调残留；重复安装无多层包装。保留既有Seals/Profile幂等回归。原生protobuf和实机由主代理后续验收，勿当主机测试已覆盖。
- [ ] TDD→聚焦→完整标准测试→自审提交，仅提交任务所属源码与测试（根STATE/其他未追踪资料由主代理管理）。普通沙箱Lua/MSYS/端口失败按原命令受控提权，不反复盲试；使用独立build/pytest-seal-ui-convergence。

报告 outputs/codex-seal-ui-convergence-report.md，提供原源行号、RED/GREEN命令及结果、全量、实现取舍、文件清单、提交及疑虑。最终短答状态/提交/测试/报告，等待主代理独立复审后才部署。
