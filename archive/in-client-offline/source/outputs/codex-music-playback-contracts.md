# 原客户端音乐播放与存档契约

取证版本为 `134405862109014364`。`原客户端/` 指本项目 `outputs/game-source-134405/` 中的同版反编译 Lua。资源检查使用本地锁版文件，不涉及设备。现有离线实现已能读取音乐状态，缺少收藏和播放列表写接口。原客户端的播放入口和 70 首曲目的本地音频素材均已核实。

## 原客户端规则

| 请求 / 响应 | 原客户端行为 |
| --- | --- |
| `GetStoryListReq` 1114 / `GetStoryListRsp` 101114 | 登录和开音乐窗口会查询 `newStory=0`。响应包含 `storyList`、`staredSoundLst`、`soundPlaylist` 三组 `repeated int32`。Actor 缓存按 ID 累加解锁条目，音乐监听器以响应中的两份完整数组替换各自缓存。 |
| `OperateStarSoundReq` 1138 / `OperateStarSoundRsp` 101138 | `soundId` 是 `BaseSound.id`，`opType=1` 收藏、`2` 取消收藏。成功返回完整 `staredSoundLst`，允许清空。 |
| `OperateSoundPlayListReq` 1139 / `OperateSoundPlayListRsp` 101139 | 同一曲目 ID，`opType=1` 加入、`2` 移除、`3` 上移、`4` 下移。成功返回完整 `soundPlaylist`。客户端拦截移除最后一首，原提示为“音乐播放列表不可为空”。 |

成功响应先分派给原监听器，再调用窗口刷新回调。左侧选曲立即预听，列表右侧选中曲目后供移动和移除。收藏列表按响应数组原顺序渲染。关闭窗口回到主界面音乐，主界面按播放列表循环。原 `playIndex` 仅在进程内，冷启从 1 起。列表首次展开的红点使用原账号绑定的 `PlayerPrefs`，音乐开关和音量沿用原客户端的本地设置。这些播放与界面动作无需新增 RPC。

原主界面按 `HOME_MUSIC=10135` 控制入口，原解锁缓存已有标记时即放行，否则读取 `BaseFeature` 的等级 10 条件。首次开窗收到空列表时，原窗口会主动发 `OperateSoundPlayListReq{soundId=70160002,opType=1}`，成功回调才完整刷新。曲目 `70160002`《星光》在主界面音乐窗的 `70150001` 专辑有单独兜底，作为默认项可播。读请求无需预填该曲，默认入列也无需向 `storyList` 发放该曲。

主界面音乐窗用 `storyList` 成员筛选其余专辑曲目，过滤无可用曲目的专辑。图鉴音乐页也读取解锁缓存，该页没有主界面音乐窗的默认曲例外。`BaseSound` 给曲名与 FMOD path/bank，`BaseSoundChapter` 给专辑成员与排序。两表没有通用授权价表。音频资源存在、加入播放列表和图鉴解锁是三种独立状态。

## 离线最小实现

- 两个写接口只修改相应偏好数组，费用为零。保留 `storyList`、另一份偏好、已归档原字节及库存。新增或收藏前校验曲目存在于 `BaseSound`，并确认它在已保存的 `storyList` 中，或是原窗口默认曲 `70160002`。已保存的合法项仍可移除或重排，避免旧档因缺少单独授权记录而无法整理。严格校验 `soundId` 和 `opType` 为有效整数及适用枚举，锁定或未知曲目请求无写入。
- 保守本地规则为首次加入尾部，上下移各交换相邻项，删除保持其他项相对顺序，重复加入不产生第二份。例为 `[70160002,70160001,70160003]` 上移末项得到 `[70160002,70160003,70160001]`。重复加入、移除非成员、移动非成员及首尾越界可按无变化成功返回现存完整数组，且零写入。直接请求删除唯一曲目可走错误分支并保持零写入。原服插入位置、移动算法及这些异常的具体回码未有可用回包，前述行为属于本地实现约定。不要借首次读取重排、去重或重写旧归档。
- 复用当前 `GetStoryListReq` 的归档回放和 `storyData`。现有读取标记 `storyDirty` 与归档通用迁移推导的 `storyDataDirty` 不一致，须统一读取与迁移的标记，或使用独立的偏好覆盖字段。无真实变更继续用现有归档回放。首次变化与本地回执一起原子保存，冷启、重进窗口和登录查询都应返回三份数组。
- 按现有本地会话、协议名、sequence 识别重发。一次真实上移只能移动一格，第二次真实点击需拥有新的 sequence。历史回执不可让较新的原缓存退回旧数组，原 Net 同 sequence 去重和直接本地重放都应纳入检查。现有 `settle_once` 首次调用总会存回执，判定无变化后应跳过它。可在会话内记住无变化的 sequence，防止先碰边后排序、原请求重发时意外变成有效操作。只读、拒绝、无变化与重发还须绕开请求统一入口可能发生写入的体力刷新。现有进度记录没有音乐映射，音乐操作无需新增。验收同时比对存档 revision、写入次数和前后序列化内容。

## 解锁发放的证据边界

协议 `TUPLE_TYPE.BGM=6`。锁版 `BaseManorEvent` 的 `76710001`、`76710002` 分别配置奖励 `6:70160001:1`、`6:70160002:1`。`BaseActivityShopGrid` 的 `70480114` 配置 `6:70160035:1`，售单费用为 `1:21000027:3`，限购字段为 1。这些是各原系统的发放配置。原探索响应在收到 BGM tuple 时通知图鉴，图鉴再读取 `GetStoryListReq{newStory=0}` 刷新授权。两份收藏和播放列表接口没有发放响应。

探索的真实事件生成与出现条件、完成及重复结算，以及历史活动商店可用时段、购买状态和持久授权落点，仍需各自的原链路证据。音乐窗口可先完整编辑已解锁曲目并照原流程播放。普通曲目发放保持待证，独立验收槽可使用明确标记的已解锁夹具。非零 `newStory` 的语义未由本次音乐调用点证明，不可用它授予歌曲。

## 本地文件与实机验收

`BaseSound` 70 项全部在 5 个专辑中，每首曲目的 event path 在 `BaseSoundPath` 恰有一个映射。锁版 `resources/134405862109014364/catalogs/Other.json` 映射到 69 个唯一歌曲 bank。逐个复核源 bundle 的长度及 MD5，在内存用 UnityPy 解出 `TextAsset`，69 个均实际包含 `RIFF/FEV` bank 与内嵌 `FSB5` 样本。`Master` 和 `Master.strings` 的两份 bundle 同样通过长度、MD5 和 bank 头检查。官方 APK 包含 Android 的 `libfmod.so` 与 `libfmodstudio.so`。

| 原曲目 | `BaseSoundPath.id` | 已核实本地 bundle MD5 |
| --- | ---: | --- |
| `70160002` 星光 | 1001 | `249cb479178398fdaa7aab029ac5df4d` |
| `70160001` 同专辑曲 | 1010 | `9fec48eedfa1c9e09bb903d8403ebc65` |
| `70160003` 同专辑曲 | 40009 | `67ee70bffcc5e9636f627e888ab76ff1` |

主界面音符入口打开 `MusicWindow`，曲目行按 `BaseSound.path` 映射到 `BaseSoundPath`，`SoundUtil.PlayMusic` 用实际 path/bank 调用 `SoundManager:PlayMusicSound`。关闭音乐窗后 `SoundUtil.PlayHomeMusic` 从列表和进程内索引取曲，设置原轮播计时器。图鉴通过 `MusicPlayWindow` 用 `BaseSound` 的 path/bank 直接播放，能读取持续时间与时间位置，并支持暂停/恢复。这轮确认了调用链和声音载荷，实际发声及事件时间推进留给原 UI 验收。

1. 隔离槽保留真实授权或显式加入测试授权 `70160001`、`70160003`。分别覆盖空列表首次开窗只入列 `70160002`、已有列表进窗零写入，以及等级 9 无入口、等级 10 有入口的实际路径，后两者用无继承 10135 的测试槽。
2. 在原窗用三首曲实点收藏、取消收藏、加入、上下移、删除和碰边，确认回包数组、缓存和界面顺序一致，清空收藏有效。删到最后一首再点移除，需见原提示且无写入。非法 ID、非法操作、未授权曲目、重复加入、同 sequence 重发和独立的新 sequence 分别核验。紧邻操作前后比对修订号、保存次数、`storyList` 和库存。
3. 点两首不同曲目实际听音，记录原 FMOD 有效实例、配置对应 event、正持续时间与随采样前进的 `getTimelinePosition()`。关闭音乐窗后验证主界面切回并跳下一曲。图鉴若纳入此次实机范围，再核对暂停/继续后的时间位置与声音。冷启验证已保存的列表顺序与收藏恢复、播放索引归 1，已锁定曲目仍锁定。

## 关键锚点

1. `build/protocol-current.proto:580`，读和两种写请求与响应结构。同文件 `:2202` 为两组写消息号，`:4674` 为账号音乐数据，`:6347` 为奖励枚举。
2. `原客户端/MusicPlaybackService.lua:1`，实际发送、三个响应监听与整份数组缓存替换。
3. `原客户端/MusicPlaybackMgr.lua:17`，操作枚举、最后一曲限制与轮播。`原客户端/MusicPlaybackData.lua:14` 为索引的默认值和清空行为。
4. `原客户端/ActorService.lua:309`，`GetStoryList` 读及原 Actor 缓存消费。`原客户端/ActorData.lua:94` 按 ID 累加解锁。
5. `原客户端/Net.lua:43`，去重、先监听后回调及错误分支。同文件 `:117` 展示重发沿用 sequence。
6. `原客户端/HomeWindow.lua:921`，主界面入口。`原客户端/BaseFeature.lua:330` 为入口等级条件。
7. `原客户端/MusicWindow.lua:103`，按曲目试听、收藏与 path 映射。同文件 `:220` 为默认曲及专辑过滤，`:311` 为原首次入列，`:344` 为原列表动作，`:369` 为关闭恢复。
8. `原客户端/StoryMgr.lua:126`，`storyList` 筛选曲目。同文件 `:204` 读取并排序原专辑。
9. `原客户端/BaseSoundChapter.lua:2`，默认专辑及曲目。`原客户端/BaseSound.lua:21` 与 `原客户端/BaseSoundPath.lua:2` 分别为默认曲与路径 ID 映射。
10. `原客户端/SoundUtil.lua:153`，真正的 FMOD 播放与计时链。同文件 `:243` 为主界面回退与轮播路径。
11. `原客户端/StoryWindow.lua:252`，图鉴真实入口。`原客户端/MusicPlayWindow.lua:126` 为 bank 播放、时长与声谱。
12. `原客户端/BaseManorEvent.lua:3640`，探索奖励配置。`原客户端/BaseActivityShopGrid.lua:38` 为活动兑换配置。
13. `原客户端/AbyssExploreService.lua:252`，探索原响应消费。`原客户端/HandBookEventWindow.lua:43` 为图鉴领取弹窗后的重新查询。
14. `patches/lua/OfflineBootstrap.lua:274`，离线已注册音乐读取，同文件 `:222` 为归档/本地选择，`:686` 为通用请求写入风险。`outputs/rpc-coverage.json:2114` 记录两个写请求待实现。
15. `patches/lua/OfflineArchive.lua:14`，`GetStoryListRsp` 与 `storyData` 关联，同文件 `:101` 为原字节回放，`:154` 为迁移脏标记检查。
16. `patches/lua/OfflineProfile.lua:271`，回执去重与首次持久化的现有行为。
17. `tools/resource_mirror.py:73`，对原锁版资源清单的解析入口。`tools/lua_bundle.py:36` 为提取 bank 用到的 UnityFS 读取方式。
