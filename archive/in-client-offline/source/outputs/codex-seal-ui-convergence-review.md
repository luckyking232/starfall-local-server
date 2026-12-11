# 原印章UI收敛独立评审

初审 base6be876c..07c60da：规格失败，质量Needs fixes；无Critical、1 Important、无Minor。独立sol高模式只读评审，未重复全量。

Important：原SealService.lua:40-42先整行更新缓存，而OfflineSealUI.lua:187的视图代次检查发生在其后。真实原Net/MsgWaiter+生产OfflineSeals的一项只读聚焦实验：旧窗3→4的seq2保持未消费，重开后新4→5的seq4先回，随后旧seq2正常dispatcher投递。输出 `REORDER stored=5 cache=4 before=5 after=4 oldSequence=2 newSequence=4 remaining=0`，断言expected5got4。不是把已消费序号直接调用消费者。已交实现者补生产投递回归并修复，不改历史回执。

已确认优点：原动画参数保留，收敛在回调栈外且双动画空闲后执行，真实错误走独立回调；先使旧闭包失效再清/取消原生动画。原生protobuf、XLua接口与实际窗口隐藏/取消仍待设备，不以主机40聚焦/261全量代替实机。

复审07c60da..474177c：规格符合、质量Approved，无Critical/Important/Minor。OfflineBootstrap.lua:742/759只对真实成功响应在原Net分发前读取最新已提交数据并编码；OfflineSeals.lua:379投影六类原DTO，无写档、无重新结算、sequence/retCode不变。tests/lua/offline_seal_ui_test.lua:515保留两个不同的未消费waiter并断言历史回执4和5不变；tests/lua/offline_bootstrap_test.lua:1496对六类生产响应倒序验证原缓存及无写档。实现报告41聚焦/262全量，复审未重复运行已报告测试。原生与实机边界继续待验。
