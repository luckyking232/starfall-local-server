# 音乐偏好独立复审

修正候选 `848986888a9e0b231a6325636ff8d134282e822c` 通过独立规格与质量复审。初始候选 `879e3a6e8e866b29496c3cb11bb0739bc2a68f33` 的两处 P2 已关闭。实现限于有据音乐偏好分支，设备验收待进行。基线为 `55093af7a078ab7f983bbb51bdd34d07feaee531`，原资料锁版 `134405862109014364`。

## 初次规格复审

- **[P2] 部分旧档缺少 `storyList` 时，冷读遗漏原归档授权。** 在独立临时 Profile 中保留 `storyData.staredSoundLst`、`soundPlaylist` 与 `extension.token`，省略 `storyData.storyList` 和两个 dirty 别名，并让档案经历扩展迁移。活动归档的原字节含 `storyList=[70030001]`。候选整体保留已有 `storyData`，随后因三数组有差异采用本地投影，把缺失的 `storyList` 当空数组成功返回。原 Actor 监听器收到成功响应后仍缺 `70030001`。基线同一夹具回放原字节，Actor 得到 `70030001`，同时覆盖了该扩展字段。候选需兼顾两项保留要求。补测应同时覆盖干净旧档缺失字段、显式空数组、任一 dirty 别名、已有偏好和其他字段。 [迁移](../patches/lua/OfflineArchive.lua) · [读取与投影](../patches/lua/OfflineMusicPreferences.lua)

- 原空列表通过原 `MusicWindow` 发 `70160002/opType=1`，只写唯一曲目；非零 `newStory` 查询依旧只读。普通首收藏需要 `BaseSound`、`storyList` 与专辑子项均有效，默认曲按默认专辑例外处理。取消和播放列表删除按原数组相对次序，保留播放列表最后一首。旧档合法成员的删除无需另造曲目授权。非空数组新增、非默认首曲及上下移动均有明确暂挂原因。 [六分支证据](codex-music-operation-evidence.md) · [集中缺证台账](../docs/original-rule-gap-register.md)

## 初次质量复审

- **[P2] 损坏偏好可能让 `GetStoryList` 在封包时中断，原 waiter 没有回包。** 同一临时旧档改为 `staredSoundLst=true`，其余不变。写请求有双数组校验，读端会把布尔值直接送入 repeated 字段编码。候选的 `buildResponse` 在处理器保护区外编码，定向宿主实测 `attempt to index a boolean value`，分发数和成功回调数均为 `0`。基线同输入正常分发一次归档响应并调用回调。`GetStoryList` 是登录和原音乐窗共用入口。修复时需要保留损坏存档原值，让原客户端收到校验过的数据或受控错误，并验证原 waiter 结束以及全链零写。宿主错误文本来自有限二进制替身，原生 protobuf 的同输入错误文本尚未测。 [读端投影](../patches/lua/OfflineMusicPreferences.lua) · [编码与分发](../patches/lua/OfflineBootstrap.lua) · [原消费者](codex-music-playback-contracts.md)

- `settle_once` 按协议、槽位、持久会话和规范化 uint32 序号去重，可变返回值与已保存回执隔离。历史成功回执保持原数组，分发时另读当前相应数组；不同 waiter 的旧读、旧收藏写和旧播放列表写均经过原分发器。旧无变化序号在较新相反写入后重送保持零写，原客户端收到当前状态；该内存去重随会话结束。测试包含精确 64 位 UIN/物品身份、独立槽、主备和前一次提交回执。 [事务实现](../patches/lua/OfflineMusicPreferences.lua) · [宿主规格](../tests/lua/offline_music_preferences_test.lua)

- 原窗口、播放索引与音频脚本均未在固定差异出现。宿主走原 `Net`、`MsgWaiter` 和消费回调，用 `Protoc` 从锁版 schema 取得字段布局，使用独立原字节常量验证 packed 单值和空 repeated 省略后的默认数组。该替身覆盖本规格用到的编码与默认语义。原 APK 编码、真实 UI 与 FMOD 仍需设备验收。 [宿主二进制替身](../tests/lua/music_host_pb.lua) · [实施验证](codex-music-preferences-report.md)

## 独立复验

- 独立运行 `python -B -m pytest -q --tb=short tests/test_offline_music_preferences_lua.py -k 'window or interleave or noop-replay or ordered-removal' --basetemp=build/pytest-music-preferences-review`。结果 `4 passed, 7 deselected`，耗时 `1.20s`。固定提交范围 `git diff --check` 退出 `0`。普通沙箱启动 Windows Lua 报 `WinError 623`，随后受控重跑同一条独立探针命令成功。
- 两个独立旧档试验均沿用原 Net、MsgWaiter、实际 Profile JSON、候选测试的二进制替身及同一归档 fixture。以相同 fixture 分别加载候选和基线的 Bootstrap、Archive，比较 `GetStoryList` 的原字节、Actor 授权、分发次数、回调次数与持久扩展字段。临时探针在 `build/music-review-probe.py`，没有修改实现文件、设备或原归档。
- 实施报告的 365 项标准、108 项集中、最终 11 项音乐通过数来自实现者记录。覆盖仍是 296 个原调用中的 103 个完整本地、20 个部分本地、3 个缺证停用、170 个待接。三个 `disabled_evidence` 是 `SaleItemReq`、`GetExpeditionInfoReq` 和 `GetExpeditionRewardReq`。真实支付按项目政策继续单独禁用。音源和单项音乐路径的验收不能用于认定音乐全系统完成。 [覆盖分类](../tools/rpc_coverage.py) · [实施验证](codex-music-preferences-report.md)

## 修正候选的规格复审

- **原 P2 已关闭。** 干净旧档仅从活动归档读取缺失的字段。已有顺序、显式空数组和扩展字段得以保留。两种 dirty 别名独立阻止继承，已有归档授权由原 Actor 监听器消费。读入只修改 Profile 的副本。首笔有效偏好写会保存已继承的授权和另一份偏好，使当前投影在切换为 dirty 及冷启后继续成立。独立追加探针验证已有授权与继承的两数组整体匹配归档时，回包逐字节等于归档，持久档保留字段缺失原状，查询零写。 [读写验证](../tests/lua/offline_music_preferences_test.lua) · [快照实现](../patches/lua/OfflineMusicPreferences.lua)

## 修正候选的质量复审

- **原 P2 已关闭。** 投影先校验三个数组。布尔值、稀疏或重复偏好、无配置的偏好 ID、损坏的授权数组及无效的 `storyData` 都得到受控失败。定向宿主测试观察到一份 `-1000` 回包、一次原错误回调、原 waiter 清除和等待层隐藏调用，成功监听器和磁盘保存均未触发。
- 独立追加探针发送序号 `1201` 收藏，随后由 `1202` 取消，并在旧 waiter 仍待交付时令另一份偏好变为损坏值。旧 waiter 收到一次错误，较新取消继续留在缓存，`1201` 的已存成功回执逐项仍为原收藏。恢复有效档案后重放 `1201`，原客户端收到最新空数组，历史回执和存档字节、修订号、写盘计数及业务时钟均未变化。该探针使用原 `Net` 和 `MsgWaiter` Lua、实际 Profile JSON 及有限二进制 codec 替身。
- 独立运行 `python -B -m pytest -q --tb=short tests/test_offline_music_preferences_lua.py -k 'missing or empty-clean or damaged or interleave' --basetemp=build/pytest-music-preferences-fix-review`，结果 `7 passed, 10 deselected`，耗时 `0.94s`。额外两条探针通过，命令为 `python -B build/music-fix-review-probe.py`。修正提交范围 `git diff --check` 通过。实施者记录 131 项聚焦和 371 项标准测试通过，标准耗时 `100.43s`。
- 本轮未发现新的阻塞问题，宿主复审可以进入固定包设备验收。当前证据覆盖锁版 schema 的有限 wire codec 和原 Lua 回调。原 APK protobuf、真实等待层、必要信息失败后的实际返回登录，以及窗口和 FMOD 尚待设备验证。 [实施验证](codex-music-preferences-report.md)
