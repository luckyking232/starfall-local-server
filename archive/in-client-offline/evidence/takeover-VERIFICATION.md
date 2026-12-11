# 本轮核验记录

2026-12-10，项目当前主树HEAD为6f9bb4d，包含既有世界BOSS等未提交文件。只核验，不修复、提交、部署或操作设备。标准测试的执行对象是当前脏工作树，不是竞技隔离候选21210be。

## 标准测试

```powershell
python -X utf8 -B -m pytest -q --tb=short -p no:cacheprovider --basetemp=outputs/takeover-20261210/pytest-controlled-20261210 --junitxml=outputs/takeover-20261210/pytest-controlled.xml
```

受控权限，`PYTHONDONTWRITEBYTECODE=1`，本地429项全部执行。结果：**426 passed / 3 failed / 0 errors / 0 skipped**。pytest文本用时203.47秒，JUnit报告203.364秒，外层启动和收集包装205.304秒。退出码1。

[完整日志](pytest-controlled.log) · [结构化运行结果](pytest-controlled-result.json) · [JUnit](pytest-controlled.xml)

| 失败项 | 本轮直接证据 | 判断 |
| --- | --- | --- |
| `test_updateinfo_asset_matches_resources` | 伴侣资产517B/SHA256 a58d1535…，冻结资源534B/SHA256 455d4e48…；解析JSON值相同，原件CRLF替换LF后与资产完全相同 | 当前源码资产没有满足原始响应逐字节一致要求。与已安装历史APK内的字节是否一致须分开核对，本轮未构建/安装 |
| `test_original_world_boss_services` | `offline_bootstrap_test.lua:623`调用`(root, case, directory, arg[4], flush, eq)`；callee第一行仍`(root, case, directory, flush, eq)`，第77行调用`flush`报nil | 与既有冻结交接记录的半完成参数接线一致；当前候选无法引用此前中间1 passed作为GREEN |
| `test_real_sources_generate_current_ledger` | 第422行期待127路由/103 implemented/169未接，当前该测试直接调用得到126/102/170；完整模块CLI另有口径 | 既有静态登记和真实分流存在漂移，需要独立收口；数字不能代表完整可玩度 |

字节比较的机读证据：[updateinfo-byte-comparison.json](updateinfo-byte-comparison.json)。本轮没有仅为测试通过而改写原件、资产或预期计数。

## 普通沙箱与受控权限对照

第一次完整标准在普通沙箱执行，相同测试选择，使用独立的sandbox输出目录，结果161通过、268失败，pytest165.30秒，包装174.73秒。多项Lua启动在Windows CreateProcess阶段报WinError623，不能全部解释成业务逻辑失败。[原日志](pytest-sandbox.log) · [运行结果](pytest-sandbox-result.json)

单独执行以下同一命令，普通沙箱结果1失败、11未选择，错误在Lua进程创建；受控权限结果1通过、11未选择，0.19秒。随后完整受控运行，保留上节三个失败。

```powershell
python -X utf8 -B -m pytest -q --tb=short -p no:cacheprovider tests/test_offline_gacha_lua.py -k records --basetemp=outputs/takeover-20261210/pytest-environment-probe
```

普通完整套件在准备结束其重复环境失败时已自行退出。没有终止其他进程，也没有更改WSL、模拟器或网络设置。

## 文件、历史和媒体

- 主项目全文件元数据扫描353,981项，44,802,588,060字节，错误0，未遇到链接。排除`.git`与本轮接手输出；隔离竞技树仅核对Git、代码与报告，不把共享资源再计一遍。
- 工程239文本和1二进制元数据的240项清单与当前六目录一致；本轮开始与结束另以SHA256比对工程文件，结果写入最终验证JSON。
- Kimi9454次调用逐条配对，40日志行数和39子任务齐全；唯一无结果调用是早期M6427。原始输入输出保持在ZIP，不复制凭据和个人回包。
- 旧Codex550,934,553B原记录已解析公开消息和顶层工具索引；历史消息是状态证据，不是本轮执行指令。
- 研究视频核对15个分P的时长、容器与大小，正片454个去重抽样时间位置；3个离线短片27帧，已有剪片9帧，截图9张。连续播放0分钟，未做听音或全片观看声明。视频内容SHA256沿用原清单，并非本轮全部重新计算。
- 报告本地链接和媒体路径完成后统一检查；详见[最终核验机读记录](final-verification.json)。

## 未做的验证

本轮没有原APK实机操作、断网/飞行冷启、全新设备安装导入、完整新号开荒、各期活动全覆盖或当前部署文件与设备槽读回。已有相应历史资料在各自报告中标明版本和范围。426项自动测试通过不代替这些验收。
