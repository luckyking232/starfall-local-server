# 复用已验证主档以降低原UI同步存档开销

工程<WORKSPACE>/starfall-offline，基线5e404fe22429a3892a5605ab4799ad1fe677011d（战斗收益边界已独立Approved、288标准测试）。当前设备固定6986cf6，由主代理独立验收。此任务是原UI实机发现的同步开销修复，不更改游戏规则、文件格式、事务语义或其它模块。

先读 outputs/codex-profile-io-performance-analysis.md（15锚点）和OfflineProfile.lua。暖缓存已有，不能再以“加一个load缓存”代替查明原因。真实约0.75MB研究副本的Windows Lua单样本：一次印章成长存档路径594ms，handler529ms、save463ms，校验旧主档解码185ms+还原31ms；6次普通整档深复制。实机6986cf6在一次17级成长中，Unity实时钟环绕真实Net.Send测1010.25ms、进程CPU1135.71ms，下一帧unscaledDeltaTime1033.33ms。Stopwatch.StartNew未导出，采样已改用Unity实时钟并在调用真实send前恢复原函数；采样不改字段或经济事务。实际日志目前在设备offline_seals_ui_report.txt，主代理会保存outputs/offline-seals-ui-report.txt。不能将宿主时长冒充安卓分项。

确定方案：每个store仅保留其已验证的主档文本。仍每次从真实主档ReadAllText，只有与此前已验证内容精确相同才可跳过重复JSON解码/还原；内容不同、冷启动、已损坏/回退或未知状态走现有完整校验。不得仅信mtime/长度/存在性，不跳实际读盘，不让坏主档覆盖最后有效备份。文件写入与Copy顺序保持，格式/版本不变。另可消除store.save最后对私有新envelope的冗余clone：输入profile已经clone，私有envelope不逃逸；load返回值与传入profile仍要隔离。若无法证明所有权则保留该clone，先做验证文本复用。

- [ ] TDD先给有意义RED：暖store连续保存相同已验证主档时仍重复解码。用真实OfflineProfile/原Json、可观察的解码边界计数及真实磁盘或现有文件系统夹具，不只断言新内部变量。性能回归计数是需求所需的重复校验行为，不用易抖动的绝对耗时门槛作CI测试。
- [ ] 已验证主档文本的来源仅是成功读主档并完整验证，或本store完成受验证内容的成功写入。load_backup/读取回退档不能冒充当前主档已健康；save/import失败清理可信文本并按现有规则失效currentEnvelope，下次读和新实例恢复一致。合法外部替换/空档/坏档/同长度不同内容都要重新验证，不能因缓存健康而误旋转备份。现有暖load不主动重载外部改档的语义不扩散改变。
- [ ] 新旧slot及多个store实例的可信文本各自隔离；冷启动不持久化“可信”标志。显式import_text及后续save走正确路径，非法导入保留旧档。主档坏+好备份+第二次写中断的原Critical回归必须保持。补写入各失败点后重试、备份保留/健康旋转及缓存失效的必要覆盖。64位数字值/稀疏数字键/幂等首次结果/跨档与嵌套事务拒绝保持。
- [ ] 若去掉私有envelope冗余clone，验证save调用方之后修改传入profile、mutator保留的draft及load返回值，均不能改变已提交缓存/磁盘；回执返回对象同样不能变成缓存别名。不要减少必需的事务草稿/外部返回隔离，不把可变profile引用交给UI来省复制。
- [ ] 仅改OfflineProfile.lua及必要Profile回归（源/测试独占），不改Bootstrap/Seals/其它经济模块、不改STATE/设备/私档/原资源。用build/codex-profile-io-performance/measure.lua的同一方法，在独立副本做小样本前后对照并验证输出/备份/输入不变，最多5次。报告解码次数、字节量、宿主时长及边界；真实设备时长由主代理复核。无需引入日志数据库/格式迁移/异步提交框架。
- [ ] 聚焦Profile/JSON/Bootstrap/Seals后完整标准测试、自审/diff --check、只提交任务所属文件。普通沙箱Lua/MSYS等已知权限失败原命令受控提权。独立build/pytest-profile-save-cost。

报告 outputs/codex-profile-save-cost-report.md：RED/GREEN、故障点与多实例/slot覆盖、前后计数与宿主时长、文件/提交、自审与未覆盖风险；短答状态/SHA/测试/报告，交独立规格+质量复审后才部署。
