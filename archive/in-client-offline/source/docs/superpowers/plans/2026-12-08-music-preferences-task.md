# 原音乐收藏与播放列表的有据分支

按完整原客户端离线计划继续。用户明确“保持原版要求，缺证分支暂挂，最后集中核对”；禁止把未知音乐排序补成本地规则，也不把默认一首曲可播当全部音乐/全部系统完成。实施基线由根在原远征窗口独立Approved后指定。先读 outputs/codex-music-playback-contracts.md、outputs/codex-music-operation-evidence.md，以及原MusicWindow、MusicPlaybackService/Data/Mgr、StoryMgr、SoundUtil和多行协议。冻结Lua/音乐bank只读，不访问原服务器。

## 原规则与范围

- 正确请求为OperateStarSoundReq和OperateSoundPlayListReq，单个soundId/opType。读取仍通过GetStoryListReq/Rsp的storyList、staredSoundLst、soundPlaylist。候选可新增OfflineMusicPreferences模块，最小接Bootstrap/Archive/loader与覆盖；不要改原窗口/音效脚本、Profile核心、奖励经济或其它玩法。
- 原空播放列表会明确由原MusicWindow请求将70160002作为唯一项加入，opType1；这是默认专辑的原例外，不向storyList发放音乐解锁。只读查询本身不初始化存档。原已有非空列表按原样保留，不能自动删、补或排序。
- 收藏opType1仅开放空收藏的第一首原可见曲目（已授权专辑/曲目关系或默认曲例外），结果唯一；取消已有收藏opType2可清空，保留幸存项相对次序。删除已有播放列表曲目opType2只在至少保留一首时开放，保留其它曲目次序。音频物品和BaseSound不是同一ID集合，不把音乐当普通库存。取消/移除既有合法旧偏好不能凭空赋予或收回曲目权限。
- 明确暂挂：两类非空数组加入新成员的插入位置；播放列表opType3/4的步长与首尾行为。原仅表达方向，未提供目标位置，原服务回包才决定新次序；收藏数组同样直接影响显示，不能排序为集合。删除最后一首由原前端明确拒绝，绕过输入也保持零写。重复同值/删除非成员、未知/未授权曲、非法字段/格式/原服异常回码需区分零写与原服证据，不能伪称已抓原包或发空成功敷衍。
- 有效变更只改当前槽的音乐偏好及必要dirty/回执，不动storyList授权、剧情进度、库存、角色、看板/设置、其它活动。核对实际profile.storyData及storyDirty/storyDataDirty，修复该域明确的导入/读取别名不一致，防止旧快照回灌；不得因为偏好写而清掉已解锁曲目或其它storyData字段。保留原多项数组次序、精确身份与原数据；损坏或含歧义的既有列表应整笔暂挂而非清洗后加奖。

## 事务和原消费者

所有写操作统一settle_once与规范化uint32 sequence/session/slot身份；原持久回执优先且内容不可变，返回不别名内部表。相同状态、新序号重复/非法/暂挂/重放/只读全链跳过能量时钟和独立保存。若无变更成功使用同会话回执记忆，必须覆盖“旧无变更→较新相反操作→旧请求重送”不回拨，遵循已审成员方法，并清楚记录跨重启的真实重传边界。新序号真实动作按当前状态判断。

两种响应必须是完整对应数组，原Service先替换缓存再回调，GetStoryList同时供原Story/音乐多个消费者使用。交付时重读或最小当前投影应防止不同seq的迟到旧读/旧写覆盖较新偏好；原历史回执仍原文，不能直接重写。GetStoryList读路由必须保留其它字段与多消费者，空数组通过真实pb默认值路径得到空表。不要把已消费相同seq被MsgWaiter丢弃当不同waiter迟到验证。

不修改原音画、曲目播放顺序/随机算法或UI动画。若原回调或红点有真实缓存问题，先复现再最小适配，不为宿主测试暴露生产私有接口。原存在70首/69bank是资源证据，不是已解锁/全部已能播放。

## 验收和交付

先RED再实现。真实Profile主备/另一槽/新实例，与原Net/MsgWaiter/MusicPlaybackService/Data、MusicWindow可运行的原回调验证：空列表原自动默认曲、首收藏/取消、旧多项移除保持顺序、至少留一首、重复/非法/未授权/批量形输入/缺证插入和移动零写、写盘失败全回滚、旧快照dirty别名迁移、不同seq迟到读/写及同步缓存、返回副本/数字规范化、冷启持久。原归档收藏/列表实际均空，不编造非空原服样本；宿主多曲旧档夹具明确为研究数据，不声称原服排序证据。按协议有意义断言原响应及UID/授权，不用identity codec替身称原APK。

聚焦音乐/Bootstrap/Archive/Profile/受影响覆盖及loader，随后一次标准全量、自审、diff --check、显式提交任务文件。两请求按真实partial登记，暂挂依据集中入docs/original-rule-gap-register.md。输出 outputs/codex-music-preferences-report.md，给原证据到行为、准确本地兼容映射/缺证、红绿、测试/提交和限制。不要改root STATE/SDD/设备/私有归档/冻结资源；根独立复审后固定包做真实音乐窗/冷启。用户已授权持续必要实施，不需再次征求是否允许自创缺失规则。
