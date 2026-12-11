# 花田采撷有据首局原客户端验收

固定e1830f6a07043987526aaad81bf09fff26cb93f9共39文件519952B，每个设备SHA已核。新historical-mini1-research只复制原600研究副本并改测试说明，没有生成花、分数或奖励。正式archive509/完成Mini2研究615/音乐研究614逐字节保护。安装后unroot、普通UID2000冷启session92/rev605。

原设置3行保留，实际滚动后第5行“本地历史模式 · 花田采撷”可见且可点；原Info55 native269B显示总0/日0/2000、参与0/1、空记录。原主窗开始打开原游戏和321；原PauseBtn实际(313,55)，暂停时elapsed16.250009031424保持，原按钮恢复继续。原9格中心来自实际FairyGUI控件，150个ADB手势32.018秒，没有调用Lua采花或计分方法。47次真正成功采花：第1/2/3类25/14/8，原自然elapsed30.016674877534，原3花种结果与可信局都为780（25×10+14×15+8×40）。原按钮前无PlayRPC/持久历史账本、rev605不变。

实际点击原“结束采撷”，Play84/原生正文0B/ret0，rev606记一条真实记录与一次完成、780总/日/高分。原Info85 native409B更新原Main，库存仍原样。原日奖109/rev607/native24B发100深谷之花；原任务70460101/UID6937957417925110273 seq117/rev608/native73B发300深谷之花+10精良磨石。原奖窗、原任务780/2000及首档1/1、未达档1/2和原记录25/14/8、780全部实见。最终代币400、磨石158、麦穗0，没有另一历史活动账本；18对照业务字段和其它库存堆不变。三次即时原key handler重放原值、整份档案不变，不称网络重传。

观察器恢复后普通UID2000强停冷启PID21235，session92→93/rev613。3旧成功回执用原session factory和原APK真实pb encode/decode，对当时实际原响应均相等；重放前后主档全字节/rev及独立expected槽不变，21持久业务字段完全保留。原ActorData代币400/磨石158/麦穗0正确。冷启首轮连点实际进入同ID普通ActivityDungeonWindow，Main/记录探针断言未过，误导航截图另存device-codex-mini1-cold-ordinary-stage-navigation.png。随后逐窗确认Home→ActorInfo→滚动可见历史花田入口，实际重进历史Main，总分780/今日780/2000/已领controller2通过；再实点原记录页显示一条780及25/14/8。正确冷启截图device-codex-mini1-cold-original-record.png，不把普通活动页当历史恢复证据。

原Countdown和Submit的Lua OnClose入口均已不在native名称表，后续采样为Game或Main。没有观察到旧OnClose迟到新同名窗，但未全面证明二审条件性宿主顺序不能出现，保留为native生命周期合同校准项。首版帧观察器误把watch函数当窗口行，已停止并缩范围；快速后续局导航点击实际回设置，未打开原退出确认，相关截图不当取消退出或后续局提示验收。原暂停/恢复已实证，真正退出取消仍待专门原UI复核。没有因此改变原碰撞、时间或规则。

本报告只接受首自然正分局及对应三笔事务。后续局、零分、退出记账、两表次数差、2000边界和原服日界继续暂挂；不把首局代替完整小游戏/全部历史活动或整游戏完成。

证据outputs/offline-historical-mini1-report.txt、device-codex-mini1-*.png、offline-mini1-native-round1.mp4（19554086B，45秒，含暂停及后半局采花和自然结果，不宣称录有音频或覆盖完整30秒运行）；build/codex-resume-20261208/mini1-native-requests.json和mini1-after-ui.json。正式档最终恢复/工具清理仍待整个计划验收。


## 2026-12-08 原退出取消补测

同一Mini1代码、Approved28457fd包（设置新增市集），另建mini1-ui-calibration槽，从未结算研究初始600仅改夹具说明。启动605/session92，700麦穗/780成绩的既有档均未改；本槽未发分数或奖励。原Home→设置→滚动选择花田→原Main零记录→原开始、原倒计时进入小游戏，再按原CloseBtn(135,55)，实际出现“退出将不记录本次采撷结果，是否确定？”及原取消/确定两按钮。

原控制器在elapsed15.416675747761暂停，1秒后完全相同，整档字节/rev605未变。实际取消(300,620)后原ActivityMiniGameWindow恢复，elapsed18.033342258463，paused=false，仍0事务请求/整档零写。由此补齐“退出确认取消”的原生证据；不是前次点错设置的结果。

再次返回操作晚于自然30秒，实际进入零分结果页；不能算“确认退出”验收。该结果原elapsed30.000008212792、原UI获得积分0、0条花种、0业务请求，没有提交。诊断用原CloseToWindow返回Main（不冒称原退出或零分结算），全档仍605且无小游戏账本。恢复全部OnClose/Net.Send/提示观察器，原Main保持0/0与未收获。真正确认退出及零分结算仍不作通过声明。

证据outputs/offline-mini1-calibration-report.txt；原图device-codex-mini1-calibration-exit-confirm.png、…cancel-resumed.png、…exit-confirm-second.png（实际零分结果，不是第二确认）、…finished.png。清理脚本第一次直接找InitBtn上uis失败，已保留断言；源码证明共享桥包了一层，复用递归只读定位后完成，无生产修复。

原Countdown.OnClose再次看到nativeLookup=nil/isOpen=false；诊断关窗时Game/Submit亦如此。本次未出现“旧OnClose晚于新同名窗”，不把这些读数扩大为已排除该条件竞态。


### 随后补齐原“确定退出”的安全暂挂

同一校准槽再入原Main，新的基线606（上次离开Main后普通请求单独推进了一次，不能把605零写扩称整条回首页链）。只读观察实际Game在elapsed0.099999994开始后，立即实际ADB返回；原确认框/两按钮再次真实可见，elapsed0.983333274暂停，1秒保持不变。实际“确定”(1300,620)显示“退出结算待核对，未计入收获”，原文字310×31在448×44框内，返回原Main。0业务请求、整档606字节不变、无成绩或奖励账本。全部观察器再次恢复，MINI1_EXIT_FINISHED标记与device-codex-mini1-exit-retry-actual-confirm.png / device-codex-mini1-exit-deferred-native.png为证。

此项补齐原确定按钮可退出且明确暂挂的界面验收，仍未实现或声称知道原退出结算；自然零分结算仍暂挂。前次晚点自然结束的事实和诊断断言不删除。
