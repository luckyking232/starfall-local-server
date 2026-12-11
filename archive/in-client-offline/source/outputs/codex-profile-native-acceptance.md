# 存档提速的安卓原UI对照

基线不可变6986cf62af9b8ef42ca586634fc187f297594d1b与已独立复审批准8e686366bed8ab08d5396f75d579e5b78b7474ee。各自从相同字节的研究副本开始，已有job1成长1/0/1，非首次0开启规则证据；输入SHA256为ea9f406d9f39c0f55e199cc65d45cc809578949e1f4343770d371d5595bb4d41。三个原按钮操作均为1→2→3→4。每个探针在调用真实Net.Send前恢复原函数，测Unity realtimeSinceStartup墙钟及下一帧unscaledDeltaTime，未改变业务消息、经济字段或动画。

| 同序成长 | 基线同步(ms) | 修复同步(ms) | 基线下一帧(ms) | 修复下一帧(ms) |
| --- | --- | --- | --- | --- |
| 1 | 1005.76 | 676.15 | 1016.67 | 700.00 |
| 2 | 1093.19 | 531.68 | 1116.67 | 550.00 |
| 3 | 1128.69 | 707.89 | 1150.00 | 716.67 |

同步中位数1093.19→676.15ms，下降38.15%。这是三对原UI样本，不是Android各存档阶段分项。整个固定包比较还包含不走此成长分支的战斗缺证边界；宿主分项报告另见codex-profile-save-cost-report.md。当前仍有同步开销，不能据此称所有系统性能验收完成。

两档均恰三笔成功seal回执，结果等级2/3/4。actor/items/cardList/sceneInfos/chapters/teams/badges/wearInfos/battleResults/processed_battles十项业务字段完全相等。结束时store/cache/UI均4、属性16/15/240、金币766835、成长材料198450，无Lua句柄/原生Tween/transition/wait/check。每笔精确生产函数计时各一条且bareSendRestored=true。

证据：outputs/offline-seals-perf-baseline-report.txt、outputs/offline-seals-perf-clean-report.txt，build/codex-resume-20261208/seals-perf-baseline-after.json与seals-perf-candidate-clean-after.json。设备模块30文件489925B逐文件SHA已核对，所有冷启前ADB确认uid2000，未改hosts/CA。

第一次候选试采在窗口尚未展开时提前点击，没有触发成长；诊断函数来源用子串匹配，匹配到自身脚本文字，导致三层未消费探针被误认裸函数。其后第一次真实点击产生四条嵌套计时日志，但仅一笔成长；日志完整保留在offline-seals-perf-candidate-report.txt，此轮不计入最终成对统计。已修为精确chunk来源相等，另建candidate-clean槽，目视确认原强化面板后重采上述三次。没有据此更改生产源码或回滚原研究档。
