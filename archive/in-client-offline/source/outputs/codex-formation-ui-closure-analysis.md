# 原版编队返回链路核对

已确认原编队在资源关 `50130101 / scene 11` 渲染并经原开始按钮、人数确认向后端发出 Prepare，缺少普通掉落组 `22030101` 时守卫拒绝，存档版本 `560` 及字节未变。随后请求打开主线 `50110102` 时，实测仍看见资源关画面，且当时 `ClickBattle` 读取的是资源关配置。自然就绪图确认左上 `(135,50)` 是返回箭头。再次点击约 1.1 秒后，同处有点击特效，画面仍是资源关编队和人数 `1/8`。主线切换尚未取得实机证据。后续报告的 `uis=nil` 来自另一时刻的探针，需同帧核对 Lua 状态、C# 窗口记录和可见组件。 [战斗实机记录](offline-battle-evidence-report.txt#L1) · [原编队自然就绪截图](device-codex-resource-formation-natural-ready.png) · [再次返回后的截图](device-codex-resource-native-back-result.png)

## 源码能确认的链路

| 环节 | 134405 原 Lua 证据 |
| --- | --- |
| 备战请求 | `TryOpenFormationWindow` 保存上次参数，并用 `BaseStage.chapter_type` 校正场景类型。普通路径默认在响应后打开窗口，并把参数放入当前待开缓存。 [FormationMgr.lua 16–36](game-source-134405/FormationMgr.lua#L16) |
| 备战回包 | 普通回调在有 `info` 时核对缓存与回包的场景、关卡，才调用 `OpenFormationWindow`。该函数调用普通 `OpenWindow` 后清掉当前缓存，最初的请求和缓存清除均不能证明打开。 [FormationMgr.lua 50–77](game-source-134405/FormationMgr.lua#L50) |
| 同名窗口 | `OpenWindow` 默认用 HUD，`OpenWindowWithFullArg` 只有在 `IsWindowOpen(name) == false` 时才向 C# 发普通打开请求。同名已打开时进入返回 `false` 的分支，普通调用没有 `keepWindowName`，因此也不走 Jump。窗口注册还传入 `belowWindowOpr="close"`、`notReopen=true`，其原生语义须由运行时验证。 [UIHelper.lua 40–73](game-source-134405/UIHelper.lua#L40) · [LuaWinRegister.lua 188–194](game-source-134405/LuaWinRegister.lua#L188) |
| 画面参数 | 原 `OnInit` 调用 bridge `SetView`，其回调从 `bridgeObj.argTable[1]` 建立 `formationParam/stageConfig/sceneType/uis`。 `NewLuaWindow` 按窗口名复用 Lua 模块，编队源码也没有 `ReInitData`，所以模块载入或表身份不会证明本次关卡已渲染。 [FormationWindow.lua 183–216](game-source-134405/FormationWindow.lua#L183) · [UIHelper.lua 1–25](game-source-134405/UIHelper.lua#L1) |
| 编队左上返回 | 编队把 `formationParam.backFunc` 传给公共返回栏。后者优先收起已展开的功能跳转区，其次调用自定义 `backFunc`，两者皆无才调用 `UIMgr:CloseWindow("FormationWindow")`。这次探针传入的原始参数只有场景和关卡，仍应采样跳转区可见状态及实际触摸目标。 [FormationWindow.lua 2779–2795](game-source-134405/FormationWindow.lua#L2779) · [CurrencyReturnWindow.lua 46–59](game-source-134405/CurrencyReturnWindow.lua#L46) |
| 人数确认和取消 | 原 `ClickBattle` 以实际人数和上限判断是否弹人数确认。确认调用 `PrepareBattleReq`，取消参数是空表，只向 `CurrencyWindow` 发关闭请求。该弹窗的 `belowWindowOpr="none"`，因此取消时需单独验证弹窗 bridge 和可见根是否消失；编队仍留在画面本身符合这一步。 [FormationWindow.lua 3083–3101](game-source-134405/FormationWindow.lua#L3083) · [MessageBox.lua 3–12](game-source-134405/MessageBox.lua#L3) · [CurrencyWindow.lua 27–52、92–104](game-source-134405/CurrencyWindow.lua#L27) · [LuaWinRegister.lua 176–181](game-source-134405/LuaWinRegister.lua#L176) |
| 编队关闭回调 | `OnPreClose` 与 `OnHide` 只关 bloom。 `OnClose` 在 `Destroy` 清掉 `formationParam/sceneType/stageConfig` 后，才将 `uis/contentPane` 置空。只有公会战未开战的分支发送 `ExitStagePrepareReq`。因此原 Lua 若按该路径执行到清空 `uis`，同次采样中同模块的旧 `stageConfig` 也应已清空。旧截图只能证明当时仍有旧画面。 [FormationWindow.lua 2992–2998、3125–3127、3140–3164](game-source-134405/FormationWindow.lua#L3140) · [FormationWindow.lua 116–139](game-source-134405/FormationWindow.lua#L116) |
| 两类窗口管理 | Lua 把窗口操作转给 `CS.UIManager.Singleton`。同目录的 `FunctionQueueUtil` 是活动函数队列，Home 的月卡通过其中 `Shop` 项运行，月卡原关闭处理器在请求关闭后结束该项。已定位的 Lua 文本提供 C# 管理器调用入口，未找到其实现，队列无法说明 C# 何时将窗口从名单、可见树或渲染中移除。 [FunctionQueueUtil.lua 12–30、69–82](game-source-134405/FunctionQueueUtil.lua#L12) · [HomeWindow.lua 67–79](game-source-134405/HomeWindow.lua#L67) · [MonthGetWindow.lua 55–71、114–124](game-source-134405/MonthGetWindow.lua#L55) |

强开月卡时曾看到实际发奖但控制器为 0，调用 Close 后画面仍压住。原 `ShopService` 收到回包先写已领标志，再给窗口发 `GET_MONTH`，由 `ShowReward` 切到页 1。自然冷启显示已领且未弹窗，当前证据只支持强开时的观测。可在同一窗口探针中对照 UI 消息、bridge、可见根，尚未定位生产月卡故障。 [ShopService.lua 257–267](game-source-134405/ShopService.lua#L257) · [MonthGetWindow.lua 68–71、114–124](game-source-134405/MonthGetWindow.lua#L114)

## 下一次最小实机验证

1. 自然冷启至稳定 Home，从相同入口进资源关。先采打开状态，再只点一次原编队返回，不开人数确认、不发主线请求。点前后按同一次探针记录 `UIMgr:IsWindowOpen/IsWindowInList/GetTopWindow/GetWindow`，窗口及 `window.contentPane` 标识，`GRoot.inst` 到编队、确认框和 Home 的可见路径及排序。树中记录相同名字的每个对象 ID、有效可见性，以及原触摸目标和祖先路径。原游戏用 `GetWindow(...).contentPane` 访问 C# 视图，也用窗口名在 `GRoot` 查实际组件。 [AbyssExploreFramingOperation.lua 223–235](game-source-134405/AbyssExploreFramingOperation.lua#L223) · [GuideMgr.lua 595–606](game-source-134405/GuideMgr.lua#L595)
2. 同一批采样按数字索引遍历 `debug.getupvalue`，按返回的第一个值匹配名字、单独保存第二个值，并区分“找到且值为 nil”与“名字未命中”。从 `InitBtn` 取 `uis` 和 `formationParam`，从 `ClickBattle` 取 `stageConfig/sceneType`，从 `OnClose` 取 `contentPane`。同时记录 `Time.timeScale` 和帧号或非缩放时钟，点后采一批，数帧后再采一批。原 Lua 的通用转场助手允许选择是否忽略引擎时钟，尚无源码将 C# Close 与该助手绑定。 [UIHelper.lua 141–161](game-source-134405/UIHelper.lua#L141)
3. 用相同入口单独加回“打开人数确认 → 原取消 → 原编队返回”。取消后先确认 `CurrencyWindow` 的 bridge 和可见节点都消失，再点编队返回。Lua 状态已空、窗口记录仍在，说明 Lua 清理与管理器记录需要继续对齐。同一旧组件仍在可见树，记录其父层和对象 ID。窗口记录消失而画面仍在，检查同名节点、实际渲染节点或截图时间。只有相同探针看到旧窗口退出后，再发 `50110102`，记录备战响应、目标 bridge 参数、真实 `ClickBattle` 配置和屏幕关卡一致。

实机补采由设备操作者执行。这份报告基于指定 Lua 源码、已有战斗记录和设备操作者的同一实验描述。

## 同帧实机补采确认窗口已关闭

设备在时间戳 `1796714552`、帧 `40969` 同一次采样中记录 `Time.timeScale=1`。C# 管理器对 `FormationWindow` 返回 `IsWindowOpen=false`、`IsWindowInList=false`、`GetWindow=nil`，栈顶为 `HomeWindow`。Lua 按名字读取到 `InitBtn` 的 `uis/sceneType/formationParam`、`ClickBattle` 的 `stageConfig/sceneType` 和 `OnInit` 的 `contentPane/uis`，值均为 `nil`。两层结果共同确认，最新一次原返回已经关闭编队。

较早的主线请求发生在旧资源编队仍打开时，普通同名打开走了 `UIHelper` 的拦截分支。返回后约 1.1 秒的截图仅记录当时仍有旧画面，本次采样未测关闭延迟。后续由设备操作者等 `IsWindowOpen=false` 后再发主线请求，以新编队实际读取到的场景、关卡和画面核验切换。这次补采仅用于核对关闭链路，生产代码未修改。
