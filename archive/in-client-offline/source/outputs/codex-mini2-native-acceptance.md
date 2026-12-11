# 丰盈仓廪原客户端事务与微步保护验收

固定c01f0e77ee0b93734bead3b8ffd04094bccae80b，35文件499260B及新增Physics模块均逐文件设备SHA校验。保留原historical-mini2-research600副本，无历史收获账本；正式archive保护509仍同SHA ca6732f112f96d6549689a712c59fb7f69083ef75934736dd74c388d7b821110。安装时短暂root只作备份/拷贝，运行前unroot并UID2000；普通冷启进入session92/rev605。

原设置账号页原3行保留，第4行“本地历史模式 · 丰盈仓廪”实际进入原Main。原Info57只读，daily0/records0/score0。原左右/放入操作、作物碰撞合成、原暂停确认取消、原终止线和原自然结果窗均实玩。没有注入果实、分数、时长或结束事件。

第一局自然1237，原Again提交seq90/rev606，实际counts空、playSec0、原生成功整包8B。原Again回调建立不同world/pending0，原Info91恢复一次收获、1237总/日分/高分和一条记录，库存不变。第一局观测7874步/136.4666585秒，原输入=原求解、余量0、峰值30.4299、越界样本0。原暂停1秒同world/输入数3739/pending0不变，原取消续局。

第二个world发生两作物逃逸，输入最小1/60、无微步，原自然858未提交。保留末态后只为诊断用原CloseToWindow撤回该未提交局，rev606及唯一1237保持。该事件早于正常切后台测试。原冻结求解器可分别以60Hz墙角和133ms扫掠控制复现逃逸能力，但没有该设备事件的真实首跨前态，尚不能归因。现有证据不支持修改原碰撞规则，也不将本节当整体物理无缺陷验收。[原正常步出界调查](codex-mini2-second-physics-diagnosis.md)

第三个world原实玩自然788，全程观测6929输入/6926求解，实际捕获3次Unity约10µs。每次生产guard当帧不求解、余量10µs，后继1/60合并到0.016676665673003秒；累计输入与求解均147.83335457021秒、余量0，峰值39.0690、越界0。原Close提交seq156/rev607，只再计一次收获，两条原记录1237/788、累计及日分2025、高分1237、完成2。原记录页实际按时间倒序788/1237，无858。原45秒实玩视频约20.95MB。

原日奖seq162/rev608发100麦穗21001002，原GetItemTipsWindow可见100且ActorData余额100。原首档70460201/UID7370547435420536577 seq170/rev609、第二档70460202/UID7370547435420536578 seq174/rev610各发300麦穗+10精良磨石。原奖窗、任务页2/2及之后未达2/3、库存与缓存均核：麦穗700、磨石168、欧泊3510、金币696255、体力414。除两种奖励堆和历史账本/收据外，18对照业务字段及所有其它物品堆与起点完全相同。五次真实写入均即时按原session92/seq直接handler重放，原回执等值、全档不变；不是网络重传实验。

实际第三次启动捕获原warn“已完成两次，后续规则待核对”，原自动返回Main，无新world/无RPC、当前profile全字节及revision610不变。第三次、零分、提前退出、跨日和记录上限仍按原证据暂挂。仅验证明确可用范围，不以三个RPC接通代替完整历史系统。

观测器已恢复生产Net.Send/dispatcher、原class和原guard。普通UID2000再次强停冷启PID59482，session92→93/rev615。五旧回执以原session factory和原APK真实pb编码/解码，全部与实际原响应相等，重放前后当前profile完整字节/revision及独立expected槽不变。21项业务字段完全保留，包含历史账本和所有交易回执，原库存缓存仍700麦穗/168磨石。原设置实际重进Main，高分文字1237、日奖控制器2表示已领；原记录页实际仍两条倒序788/1237。这里是原UI和数据恢复，不扩称正常步墙角逃逸已解决。

证据outputs/offline-mini2-guard-native-report.txt、outputs/offline-mini2-guard-native-round1.mp4、device-codex-mini2-*.png；build/codex-resume-20261208/mini2-native-requests.json和mini2-after-ui.json。无越界第三world末150帧20972892B原字节保留mini2-third-native-no-escape.raw.json/SHA6d8336bb076289083bb1f61d1f53c5076b1fc111fda9bf221dd5d1c561667497。原Json将静态mass/inertia写裸inf，原文保持，另有仅供Python读取的非有限数派生文件；该无越界包不是第二world首失效证据。

诊断边界：首个观察器误以为Offline模块require有缓存，后取真正historyUI实例校准；原奖励页关闭后连点Back未命中，造成主窗/记录断言；原浮字采样漏动画未声称尺寸通过。错误日志完整保留，最终以同帧Top及真实RPC/状态重验，没有因此修改生产原窗口。
