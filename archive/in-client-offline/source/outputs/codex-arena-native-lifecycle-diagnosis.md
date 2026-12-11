# 原APK竞技父子窗口生命周期失败证据

本轮设备仅部署独立Approved的 `4e611ebddf7afec41758fb40b4c01f7be93718d1`，46文件627933B及341原物理模块19438731B全SHA通过。游戏新PID39944，普通UID2000，独立槽arena-practice-native/session93/revision611。正式509、Mini1的613、含已赚市集的Mini2之629、音乐614在部署前逐字节保全。伴侣仍为旧版，没有安装未验的DNS候选。

## 实际路径和失败

实点原Home→旅程→荣耀之地→原大厅→第1个本地NPC。实际10101序号67、10112序号76、1902序号77成功，原布阵显示NPC四卡及自有卡。实际将自有卡800000000000000003拖到204格，原模型显示ownCount1，未保存或开战。自有卡的内部成长索引70由原 `FormationWindow.RefreshItem` 通过 `BaseCardLevelUp.level_show` 显示为Lv40，不是竞技额外归一化规则。

实点敌卡发1414序号114（targetUin9007199254810001/cardUid90071992548100011），4e611的 `OfflineArenaTransport.lua:344` 因ui.scope为空拒绝，原资料框空白。自身waiter已释放，revision仍611，无准备/战斗/结算或localArena账本。截图 `device-codex-arena-practice-npc-card-detail.png` 保存失败，不计验收通过。

## 根因证据

- `LuaWinRegister.lua:188–193` 原FormationWindow的belowWindowOpr是close；`268–272` ArenaWindow也是close。`UIHelper.lua:52–70` 将原配置交C#UIManager。不能把原父窗正常关闭当成用户退出整条对练流程，也不能修改原配置为hide来掩盖问题。
- 实机第二次重选NPC：174/175为真实10112/1902；1796740234原Formation已打开（open=true/hidden=false/inList=true/bridge=true），随后 `OfflineArenaUI:173` 的原ArenaWindow.OnClose调用ui.leave，scope从5变nil。调用栈与前后标志保存在 `offline-arena-practice-report-before-lifecycle-fix.txt`。
- 原NPC资料弹窗打开时，Formation的open=false、hidden=true、inList=true、bridge=true；关闭资料后同一原布阵恢复open=true，drag仍存在。已关Arena则open=false、hidden=false、inList=true、bridge=false。因此IsWindowInList只含导航记录，IsWindowOpen不包括隐藏父窗，两者都不能单独作有效打开实例的判据。
- 原布阵返回大厅时，还实测到新Arena的ui.enter先发生，旧Formation的ui.leave_formation随后才调用。当前关闭包装按新context及旧模块params判定，不能用它影响新打开的所有者。

## 当前收束

没有调用窗口API冒充触摸，没有注入NPC战果或补回context。失败后记录明确FAILED；Net/MsgWaiter/FloatWarn与额外生命周期观察器均已安排原样恢复。旧原图、请求、校验与故障日志保留。修复须从固定提交的隔离工作树进行，当前世界BOSS的12文件半成品工作原样冻结在主工作树，见 `build/codex-world-boss-implementation-handoff.md`。原APK真正胜负、1414/1113、攻防、数据/时间轴/回放、冷启及性能仍未通过。
