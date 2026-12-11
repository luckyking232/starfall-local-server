# 大印章长按后面板滞后的诊断

原窗口的缓存、持久档与动画各有不同的完成时机。实机 `9332ac6` 首次长按后，存档和 `SealData` 到 15，右侧等级和左侧属性仍是 6，重开原窗口后才读到 15。第二次恢复 `Net.Send` 为真实 `OfflineBootstrap` 函数并移除两层探针后，原按钮打磨由 `15/0` 到 `15/1`。再次原生长按 12 秒，读取为 `stored=26 cache=26 ui=15 focused=true frame=156302`。这两次实测定位到原窗口显示侧。第二次数据由主代理采集，本次诊断未连接设备。[首次停在 6](device-codex-seals-level15.png) · [重开显示 15](device-codex-seals-level15-reopened.png)

## 回包和动画如何失步

1. 原长按的触发时间是 0.5 秒、间隔 0.125 秒。每次按住动作先按可见等级尝试启动一级预览，再更新目标等级并视 `waitMsg` 决定是否发请求。离线升级处理提交同一事务，响应携带完整职业行 `info`，Bootstrap 用 0.001 秒的 `LeanTween.delayedCall` 进入原网络分发。原 `Net` 先执行监听器，`SealService` 先换入 `SealData`，随后调用本次请求的原成功闭包。[长按发送](game-source-134405/SealWindow.lua#L750) · [成长事务](../patches/lua/OfflineSeals.lua#L356) · [回包调度](../patches/lua/OfflineBootstrap.lua#L747) · [原网络监听与回调顺序](game-source-134405/Net.lua#L72) · [原等级服务](game-source-134405/SealService.lua#L37)
2. 长按成功闭包总会清 `waitMsg`，但只有 `levelUpTweener` 为空才启新动画，忙时没有补记一次最终刷新。预览动画完成时先清 `levelUpTweener`、写两个等级标签，再启动 `up` transition，由它的完成闭包刷新主面板和左侧属性。因此，进度 tween A 完成而 `up` A 尚未完成的时间里，下一次手势可以启动 tween B。之后，旧 `up` A 的回调按当前缓存刷新，并直接写 `ExpProgressBar.value`。[成功分支](game-source-134405/SealWindow.lua#L780) · [进度 tween 和 `up` transition](game-source-134405/SealWindow.lua#L402) · [左属性读取缓存](game-source-134405/SealWindow.lua#L93) · [主面板赋值](game-source-134405/SealWindow.lua#L676)
3. 在公开 FairyGUI Unity 源码中，进度条 setter 如收到不同于当前 tween 目标的新值，会取消该进度 tween 且不执行其完成回调。若旧 `up` 回调遇到这个条件，B 的原 Lua `OnComplete` 永远不执行，`levelUpTweener` 留为非空。下一次手势仍会发送请求，回包仍更新缓存，但预览和成功回包都因这个标志跳过后续动画。左属性与右等级就停在旧 `up` 最后一轮写入的值。这是原 Lua 可复现的锁死路径。公开 FairyGUI `master` 用于建模，其 C# 实现尚未与该 APK 的版本逐条核对，也尚未拿到该次真机冻结时的 Lua 句柄和原生 tween 查询。公开实现还会在再次播放同一个 transition 时同步结束前一次播放，收敛逻辑应避开这层回调栈。[公开 `GProgressBar`](https://github.com/fairygui/FairyGUI-unity/blob/master/Assets/Scripts/UI/GProgressBar.cs#L95-L140) · [公开 `Transition`](https://github.com/fairygui/FairyGUI-unity/blob/master/Assets/Scripts/UI/Transition.cs)

## 原 Lua 模拟

Lua 5.4 加载未修改的 `SealWindow`、`SealService`、`SealData`。测试替身仅提供配置、UI 对象、网络与动画调度。0.130 秒的 transition 和 tween 的 3 毫秒帧偏移用于构造明确交错，这些数值来自模拟设定。控制组从 3 升到 4，缓存、右侧等级、左侧属性全部到 4。竞态组在 0.258 秒由旧 transition 刷新将 bar 从 B 的目标改到缓存值 6，B 的原生替身取消，Lua 句柄仍非空。之后继续同样的原长按动作，得到 `cache=15 level=6 leftAttribute=6 LuaHandle=cancelled nativeActive=false`。[可运行模拟](../build/codex-resume-20261208/seal-ui-timing-sim.lua)

模拟用非零响应拒绝从 0 首次成长，缓存始终为 0，原等级预览瞬时显示 2，原 transition 结束后面板显示 1，左侧属性维持原显示。原窗口以 `math.max(1, bigSealLevel)` 显示零值。该路径没有调用成功闭包，`waitMsg` 仍为真。生产端的未证路径以 `-1000` 和原警告收尾，原网络已有独立错误回调入口，三个大印章服务方法目前只传成功回调。原窗口关闭时清理该标志，因此此前只能靠关闭解除等待。[未证首次成长](../patches/lua/OfflineSeals.lua#L282) · [未证首次增幅](../patches/lua/OfflineSeals.lua#L299) · [离线错误码](../patches/lua/OfflineBootstrap.lua#L692) · [原错误分发](game-source-134405/Net.lua#L76) · [原关闭清理](game-source-134405/SealWindow.lua#L1061)

## 最小兼容适配

- 将大印章等级的两类原动画完成闭包收口为一次待刷新请求。每个真实等级成功回包也登记待刷新，包括 tween 正忙而跳过播放的分支。待刷新由活动窗口合并，在进度 tween 和 `up` transition 空闲后提交。原完成回调仅登记并安排下一 UI 帧检查，避免在旧 transition 的同步回调栈里重写进度条。长按结束可用原 FairyGUI `onEnd` 唤醒同一检查，覆盖抬手后才收到回复及最后一个预览被跳过的情况。一次待刷新最多维持一个检查，若该视图已隐藏则可由原窗口再次显示时重读缓存。[同客户端原 `onEnd` 用法](game-source-134405/AbyssExploreFastWindow.lua#L178)
- 空闲时同时调用原 `RefreshMainSealPanel(selectedTabIndex, selectedMainSealTabIndex)` 和 `RefreshAttributeAdditions(selectedTabIndex)`。两者按当前职业读取原 `SealData`，一致更新等级、等级分母和进度、两侧属性、成本与突破状态。原动画时长、`up` transition、音效、特效、按住手势和请求合并方式可沿用。对主动换职业、换子面板及关窗，将旧动画闭包绑定到发起时的视图实例与选择代次，使旧闭包无法改写当前面板。主动切换需要取消旧 tween 时，应在取消前清其 Lua 引用并使旧回调失效。若接入原生 tween 状态检查，只在确认 bar 已没有原生进度 tween 时回收悬空 Lua 引用。原 `UpdateInfo` 默认选择职业和子面板 1，所以此处直接用两个局部渲染器，避免复位用户位置。[原职业切换](game-source-134405/SealWindow.lua#L814) · [原窗口默认选择](game-source-134405/SealWindow.lua#L943)
- 打磨和增幅的成功路径继续播放原特效。给三个成长请求转交独立的错误回调，按窗口实例和请求身份释放自己的 `waitMsg`，并通过同一待刷新路径按当前缓存收敛预览。长按遇到真实拒绝时，结束本次触摸的后续请求，下一次触摸从缓存目标重新建立，避免持续报错和沿用失败目标。旧职业已发请求的回包仍能更新自己的 `SealData`，旧回调对当前职业和子面板失效。此改动只涉及原窗口的回包和显示收敛，事务、成长门槛、掉落、成本、回执和原警告继续由现有处理链执行。错误回调只释放等待与重读显示，成功闭包只由真实成功分发触发。[原单点成长与突破处理](game-source-134405/SealWindow.lua#L711) · [离线等待器透传错误回调](../patches/lua/OfflineBootstrap.lua#L815)

## 实机验收

- 用已获准研究档，首次复现冻结后、退出前读取只读探针。`luaHandle=true nativeProgress=false nativeAny=false transition=false wait=false` 直接验证悬空句柄。如果进度专用重载无法经 XLua 访问，记录 `nativeProgress=unavailable` 并保留 `nativeAny`。探针同时读取 transition 时长、当前选项、缓存、文字和帧号。[只读诊断脚本](../build/codex-resume-20261208/seals-tween-state-probe.lua)
- 适配后在原界面验证单点、超过一秒连续长按、长按到当前品质上限，以及按下期间有回包并在最后一次回包前松手。在原动画空闲后同时核对原 `SealData`、档案、等级标签、进度条、等级上限、左右属性及当前成本。连续长按的音效和动画节奏、抬手后无额外收费、事务回执与经过的成本行均一并对照。
- 在回包或动画在途时切换职业、关闭再打开窗口、打开小印章列表及切换大印章子面板。验证当前选择和自身数据，旧回调不覆盖，也不遗留等待。以材料不足与仍未证的 `0` 首次成长/增幅分别触发真实错误，核对警告、预览收敛、存档和背包未变、零成功回调、无新增回执，并且可在原窗口内重新尝试。
