# 成员图鉴、关注和事迹的原客户端验收

设备运行固定提交 af6b513（31文件476061B），后冷启升级到独立批准的6345078（31文件454190B，包含原远征缺证边界与两条短提示）。每个部署文件都比对了设备SHA256。没有部署尚在复审/修正的第2期小游戏候选。

隔离槽card-collection-research复制既有研究档，47张卡、觉醒星合计52、图鉴已用49星，复制时未改图鉴/觉醒数据。研究档原有明确标记的+3000欧泊夹具与印章材料不属于原游戏奖励。正式archive在全过程保持受保护revision509；最终比较仍逐字节相等，SHA256 ca6732f112f96d6549689a712c59fb7f69083ef75934736dd74c388d7b821110。

## 实际原界面

- 原主城事迹→成员→图鉴成长，原确认框的“全部激活”实际发送0。af6回包-1000，主档字节和revision576不变。原提示476px超过448px，实测发现后用6345078缩短为“图鉴全激活跨组及末尾待核对，暂挂”；91项Bootstrap/覆盖回归通过并独立Approved。新版冷启后从原Service受控发送0，实际381×31px、父448×44px，完整可见且整次RPC零写。新版此宽度验证为受控原Service调用，原确认按钮触达在af6验证。
- 原“激活一次”依次发送24041005、24041101、24041102，session89/sequence123、130、137，revision577、578、579。原跨组动画后已用50、51、52星，最终攻击22、防御11、生命240；存档与ActorData和真实控件一致，root.touchable恢复。47卡的attributes/power/quality/grade/level/fashionId与研究初始副本完全一致。原浮光详情显示226/58/2226，只读按原基础+徽章+印章+图鉴+属性物品相加核对，图鉴仅一次。
- 原图鉴浮光头像的礼物按钮发送FetchHandBookRewardReq，session89/sequence142，revision579→580。11份原配置普通奖各20欧泊，原奖励窗显示11项，余额3290→3510。存档和ActorData的47张handBookReward均true。使用客户端兼容的奖品元组映射，不称为同版原服成功包。
- 原成员列表关注编辑：关注10000117、10000143，取消10000117，原清空按钮，再关注10000144浮光。sequence168、169、174、177、178，revision580→585。原保存退出编辑、关闭和重开列表后浮光居首，存档/缓存只有该卡关注；看板和资产未改。
- 原成员列表OnHide实际发出六张新卡的默认衣装事迹批报，sequence196/revision586。原NEW标记消失，存档与CardMgr整型集合一致，无嵌套数组。重开后再次点击已读浮光，sequence203/revision586不变。
- 原浮光故事页自动展开个人情报，85010001，sequence212/revision587；再次点击该标题sequence215不写档。原芙蕾雅故事页85010001，sequence231/revision588；原语音页按突破一解锁85041171，sequence234/revision589；点击原“突破感悟1”显示原播放进度和字幕。原故事页滚动并点击已解锁风闻85010002，sequence243/revision590。未解锁段保持原突破门槛。

## 重放、冷启和边界

18笔原请求中14笔产生真实业务收据，其余为零写暂挂或重复读标。14笔写入当次均按真实session/sequence直接调用同领域handler重放，结果等于落盘收据且完整主档不变。这是原键handler重放，不称为原网络相同序号重传。

强停后备份card-after-ui.json（revision590），从固定6345078部署冷启；启动前ADB已unroot、id确认uid2000。新session90、revision595进入原主城。新的Profile实例中14笔旧会话收据重放全部相等；用原APK真实pb.encode/decode核对成长、11奖项UID/数量和关注字段，前后主档字节/revision不变。19项业务字段与冷启前一致，包括旧实验远征字段和回执；expected另槽原文件也不变。ActorData/CardMgr正确恢复52星、47已领、仅浮光关注及故事/语音读标。最终Net.Send恢复真正OfflineBootstrap函数。

原始日志outputs/offline-card-collection-report.txt，设备后续新增日志尚会追加。原请求pb、重放元数据、初始与完成副本存于build/codex-resume-20261208。截图device-codex-card-star-*、handbook-rewards、focus-reopened、floating-details、qualified-voice-playing与cold-home。

误读控件AttributeList的只读探针已改为原CardAttributeList，原错误保留；最早观察器漏require pb的错误发生于请求完成后，后续重测取得完整证据。误入徽章页的device-codex-card-wardrobe.png不作为衣装验收；本档非默认拥有衣装原来已读，不宣称新增衣装读标实机写入。全激活、混合隐藏奖项与未拥有预览仍按缺证登记暂挂，不称为全部成员系统或完整游戏交付。
