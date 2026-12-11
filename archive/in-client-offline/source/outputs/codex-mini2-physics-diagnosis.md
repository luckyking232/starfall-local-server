# 丰盈仓廪第 2 期原物理异常调查

设备复现捕获到首个异常求解帧。Unity 在拥挤箱体的一帧传入约 10 微秒步长，原 Lua `Arbiter` 将接触穿入深度除以该步长，刚体 47 的速度分量即时达到 `(-2732.51, 4157.93)`。已用同版原字节码和设备刚体快照重放出全部 24 个接触及对应冲量。将该小步长并入下一正常步的宿主对照保留累计模拟时间，四组对照均无出界。第一次录像的积分 66 仍只代表该局发生原合成，尚未采集该局自己的首个异常帧。[设备首次失效记录](../build/codex-resume-20261208/mini2-first-physics-failure.json) [原字节码宿主重放](../build/codex-resume-20261208/mini2-physics-host/replay-failure.lua)

## 设备现场

Approved `3186bcde61e94534013e032e43b2369051564631` 使用 `historical-mini2-research` 槽。原设置进入原主窗后，原 Info 请求与响应走完生命周期，修订号保持 600。原左移、右移和放入手势驱动原局。录像约 44.87 秒，末段仍可见箱内堆叠。局内积分后来达到 66。第二次原退出确认将局暂停，公开日志仍无 Play、日奖与任务奖励写入。[原录像](offline-mini2-native-round1.mp4) [设备原日志](offline-historical-mini2-report.txt) [局内截图](device-codex-mini2-native-merge-play.png)

设备暂停快照中，1 个 L5 在底部、1 个待放入 L4 在顶部，10 个活动刚体已越界。底部 L5 的 Lua 刚体在 `(6.1033, -8.9144)`，待放入 L4 在 `(9.1589, -0.5136)`。越界 L1 从 `(9.1589, -0.5136)` 到 `(-5665.8526, -2388.2017)`，另有刚体仍位于世界坐标 `y=+1764.77` 和 `+3205.06`。`body.x/y` 与 `transform.position` 匹配到 Unity float 的读数精度。越界体的 `velX` 已衰减到接近 0，`velY` 约 `-45.5033`，与 `gravityY=-13.72`、`damping=0.3`、当前 60 Hz 下的终端速度吻合。`gravityX=0`，单靠脱离边界后的自由落体无从生成数千世界单位的横向位移。晚期状态支持此前存在较强横向速度或坐标跳变，采样开始时已经错过该事件。[设备原日志](offline-historical-mini2-report.txt) [Body 积分](game-source-134405/Body.lua#L169)

第一次局暂停期间抽样 20 次，`Time.deltaTime` 与 `CS.UnityEngine.Time.deltaTime` 均为 `0.016666665673256`，`timeScale=1`。这是第一次局的晚期状态。第二次局的首个异常帧见下方。录制文件的编码帧率与 Unity 物理步长属于不同测量。[设备原日志](offline-historical-mini2-report.txt)

## 单位、相机和结算线

- 原窗口从 `MidRegion` 内两张区域图取得裁剪边界与中心，以 `StageCamera.main.ScreenToWorldPoint` 将 UI 点转换到世界坐标。控制器同样用 `StageCamera.main` 在屏幕与世界之间转换。作物半径在创建时乘 `UIContentScaler.scaleFactor * Stage.inst.scaleX`。容器配置中的 `5.28 × 7.4` 和墙厚 `2` 乘同一因子再乘 `100`，等价于 `528 × 740` UI 单位及墙厚 `200` 经同一比例换算。[原窗口 StartGame](game-source-134405/Activity2MiniGameWindow.lua#L231) [控制器坐标换算](game-source-134405/Activity2_MiniGameController.lua#L108) [原容器几何](game-source-134405/Activity2_MiniGameController.lua#L477)
- 设备的比例为 `1.199400305748 × 0.01111111138016 ≈ 0.01332667`。L5 的 `55 × scale = 0.73296687`，与设备刚体半径一致。原 `clampMin≈(5.39,-9.66)`、`clampMax≈(12.41,-1.25)`，横向跨度约 7.02，和 `528 × scale ≈ 7.04` 同量级。当前 `StageCamera.main.orthographic=false`，其 `orthographicSize=5` 不代表容器实际投影。控制器每个更新帧先跑物理，再将 `body.x/y` 写入 `transform.position`。这条数据流和设备读数共同指向刚体已离场。仍应记录原五个静态刚体 AABB 和实际相机往返，以判断某一面墙是否先失去接触。[设备原日志](offline-historical-mini2-report.txt) [控制器每帧更新](game-source-134405/Activity2_MiniGameController.lua#L380)
- 放入经 `world:addBody` 启动重力，待放入物体在此之前没有 `id` 和世界重力。自然结束需要已经发生普通接触的作物持续停留在触发线上超过 2 秒。出界物体即使仍在 `fruits`，也无法单凭分数触发自然结束。[原放入逻辑](game-source-134405/Activity2_MiniGameController.lua#L200) [原触发线逻辑](game-source-134405/Activity2_MiniGameController.lua#L267)

## 原求解链与历史桥

`Activity2_MiniGameController` 加载 `PhysicsScriptList`，后者装配 `Body`、`World`、`Arbiter`、`CollideManager`、`Circle`、`Polygon` 和 `Rectangle`。此路径使用 `World.New` 和 `CollideManager:collideSimple`。原文件中保留的 Unity `Collision2D` 回调和 `Bomb` 属于另一条实现路径。这局由 Lua 圆和矩形接触驱动。`JointWorld`、`ContactSolver` 也在另一条物理路径。冻结 134405 源和 Approved 的外置 Lua 中未发现名为 `MathMath` 的别名。实际数学依赖为 Lua `math`、`MathConst`、`BodyType` 和 `ShapeType`。原 `LoadCSVariable` 直接将 Unity `Time`、FairyGUI `UIContentScaler` 与 `StageCamera` 绑定给 Lua。[原装配](game-source-134405/PhysicsScriptList.lua) [物理常量](game-source-134405/PhysicsConst.lua) [Unity 类型绑定](game-source-134405/LoadCSVariable.lua#L14)

原 `World:step` 在每帧开头清理先前标记移除的 body、保存旧状态及积分速度。接着运行离散 AABB 及窄相碰撞、10 次迭代求解，再积分和更新位置。合成发生于碰撞回调中，原代码先构建新作物，再将旧 body 标记为 `_to_remove_`，追加新 body，最后调用窗口 `OnCombine`。旧体仍可能参与本步余下的接触或求解，下一步开头才实体移除。`Arbiter:isDisabled` 只过滤触发体和静态对，并未读取 `_to_remove_`。新圆初始 AABB 四项为零，第一次位置或角度更新后才有正常 AABB。这些是原实现的同帧时序，设备上是否有一对旧体参与了首个异常冲量需要按 `_sn` 核实。[控制器合成](game-source-134405/Activity2_MiniGameController.lua#L267) [移除与步进](game-source-134405/World.lua#L48) [碰撞回调](game-source-134405/CollideManager.lua#L95) [Arbiter 过滤](game-source-134405/Arbiter.lua#L84) [圆初始化](game-source-134405/Circle.lua#L13)

Approved 外置加载器仅截取白名单内离线 Lua 及原设置、印章窗口的特定入口。上述原物理模块回到原 `require`。历史入口对窗口和 Service 使用私有 `_ENV`，替代历史数据与请求归属。历史 `StartGame` 包装增加局内计分核验，`OnCombine` 包装在原控制器已经增删实体之后记录权重，再调用原窗口积分、特效及音效。当前证据没有显示由历史桥替换 World、Circle、时间或容器配置。若后续帧实测发现首个异常紧随合成，仍需以帧数据区分其原本的接触顺序与运行耗时影响。工作区与 Approved 产物的 `OfflineHistoricalMini2UI.lua` SHA-256 相同。[Approved 外置加载器](../build/releases/3186bcde61e9/o#L42) [Approved 历史桥](../build/releases/3186bcde61e9/lua/OfflineHistoricalMini2UI.lua#L259) [原窗口合成反馈](game-source-134405/Activity2MiniGameWindow.lua#L104)

## 冻结源码和发布源比对

实际抽取了官方 CDN 134405 Lua bundle 和本地 LoginScriptList stub bundle 中 14 项 `TextAsset`。两 bundle 的 MD5 分别为 `a3823a6ad7a5012068c80df2e86ebe11` 与 `872cbdf507c676862311558eb0e23061`。原窗口、控制器、`PhysicsScriptList`、`Create`、`PhysicsConst`、`World`、`Body`、`Shape`、`Circle`、`Polygon`、`Segment`、`Rectangle`、`CollideManager`、`Arbiter` 的 raw bytes 全部逐项相同。官方 raw 经过现有解码器的字节码头规范化后，与 `outputs/game-code-134405` 中 14 项逐字节相同。宿主执行的 13 项按原 opcode 映射反汇编、重编码成标准 Lua 5.4，再反向重编码，全部与冻结字节逐项 SHA-256 相同。反汇编单独确认了 `Arbiter.solve` 的偏置计算、对 `contact.depth` 的逐迭代扣减，以及反编译后显示为空的 body 类型分支。[原 Lua bundle 接入](../tools/original_lua_bundle.py#L117) [原 Arbiter 抄录](game-source-134405/Arbiter.lua#L147) [宿主反汇编](../build/codex-resume-20261208/mini2-physics-host/Arbiter.asm#L800)

`3186bcd` 是设备外置代码版本。设备记录已验证原控制器私有变量和运行数值。此处比较的是本机官方资源与本机已知 stub bundle，未读取设备原 bundle 的哈希。可对设备 `Bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle` 做只读 MD5，并记 `debug.getinfo(f, 'S')` 的 `source/line`。同时核对 `rawequal(getmetatable(world).__index.step, package.loaded.World.step)` 与 `_ENV` 中 `World`、`Circle`、`Time` 的实际绑定。若设备存在多个包覆盖来源，继续以 loader 最终采用的 TextAsset 字节或 `string.dump` 的规范化原型指令确认。

## 使用原字节码的宿主对照

宿主用 Lua 5.4.8 执行冻结控制器、World 和整个接触求解链。宿主只为 Unity 坐标往返、UI 物件和调度提供最小适配。取设备记录的 scale 与 clamp，按底部停靠位置估计容器中心，使用一次左移和放入，再右移和 8 秒连续放入的流程。RNG 用各测试种子。因此测试隔离了原解算与离线 UI 桥，只覆盖所测几何、动作时序与一段局内时间。[宿主探针](../build/codex-resume-20261208/mini2-physics-host/run.lua)

| 固定 dt | 12 秒短局 | 显著出界局 | 最大速度 | 自然结束局 |
|---|---:|---:|---:|---:|
| 0.0166666657 秒 | 120 | 0 | 16.2033 世界单位/秒 | 0 |
| 0.00833333284 秒 | 120 | 0 | 28.0876 世界单位/秒 | 0 |

显著出界阈值是相对容器中心横移大于 7 或纵移大于 8 世界单位。记录包括每个确定进入世界的刚体，覆盖原真实接触和合成。另用同一原 `World` 和原圆墙形状，让一个轻微穿入地面的圆自然进入求解，只改变该接触帧的 dt。后续全部恢复为 60 Hz。[宿主探针](../build/codex-resume-20261208/mini2-physics-host/run.lua#L49)

| 圆的接触帧 dt | 接触前 y | 当帧 vy | 下一 60 Hz 帧 y | 再经约一秒 y |
|---|---:|---:|---:|---:|
| 0.0166666657 秒 | 0.486208 | 0.076799 | 0.488398 | 0.489468 |
| 0.000001 秒 | 0.486208 | 1469.114155 | 24.846693 | 1277.613366 |
| 0.0000001 秒 | 0.486208 | 14691.192741 | 244.112817 | 12830.322204 |

小步长实验确认该机制能产生同数量级的有限速度和跨墙位移，未证明设备曾使用该步长。宽步长或现有高速也可能穿透，因为宽相按离散 AABB、步末才更新位置，未见连续碰撞检测。另一个机制是圆圆同心时 `distance=0`，两处使用 `1/distance`，可产生非有限 normal 和冲量。设备晚期刚体仍为有限数，当前采样更支持有限大冲量。若首个异常帧给出正常 dt、有限位置与异常大冲量，应向前看该接触的 `depth`、`normalMass`、ID、同帧移除体和静态壁位置。[原离散步进](game-source-134405/World.lua#L78) [圆圆零距参与点](game-source-134405/CollideManager.lua#L182) [原偏置计算](game-source-134405/Arbiter.lua#L151)

## 首个越界的设备采样方法

1. 当前暂停数据已经保存。静态配置一次取 `world.bodies` 的前五个静态 body，包括 `id/_sn/bodyType/isTrigger`、`aabb[1..4]`、`vertices` 与 `normals`。再取 scale、`clampMin/Max`、相机和字段版本。主世界可以由 `debug.getupvalue(controller.DropReadyFruit, ...)` 找名为 `world` 的 upvalue。控制器 `fruits` 可从 `CreateReadyFruit → CreateFruit → fruits` 读取。用 `f.body == body` 关联，另记录 `f.level`、`f.collide`、`f.stayGameOverLine`。
2. 新局用真实放入与移动操作，逐帧采集原 `World:step` 的入参 dt、`Time.frameCount`、`Time.deltaTime`、`Time.unscaledDeltaTime`、`Time.timeScale`。可在世界实例观察单次原 `step` 的入出，保留原参数与原返回。优先保留最近 60 帧的内存环，首次超过 100 世界单位/秒、越过完整静态壁外沿或出现 `v ~= v` 时一次落日志。先留首个受影响的有效刚体 `id/_sn`、当前 `x/y`、`last.x/y`、`lastVelX/Y`、`velX/Y/velAng`、`center`、`aabb`、`radius`、`_to_remove_` 和 `sleeping`。新合成体可能没有完整上帧字段。只将 `#bodies` 和原 `BODY_SN_SEED` 用于理解同帧增加及移除。
3. 首个异常帧从 `world.collideManager.arbiters[1..arbiterCount]` 取与异常体 `rawequal(arb.bodyA, body)` 或 `rawequal(arb.bodyB, body)` 的接触，保留双方 ID 及移除状态、`normal`、`overlap`、`key`、`contactCount` 和 `contacts` 内的 `depth`、`contactOnA/B`、`normalImpulse`、`tangentImpulse`、`normalMass`、`velocityBias`。`depth` 已在迭代中消减，墙面初始深度可由 `(contactOnA-contactOnB)·normal - collisionSlop` 重算，圆圆初始深度为 `overlap - collisionSlop`。`lastDataA/B` 仅是最后一次求解迭代前的速度。首个异常体若缺相关接触，向前一帧检查是否已有速度异常、是否在旧 AABB 采样时已跨墙，并对照相邻几帧的 `x/y` 与输入序列。
4. 原版对照需要同版原窗口、物理 TextAsset 和原输入路径，在可用的原入口做同布局、同模拟器配置与同操作间隔的自然局。先做单果稳定落底，再做按录像的长按段和记录实际出生等级序列。设备尚无可直接进入过期原活动的普通入口证据。原客户端可用时，应以只读/不结算方式完成两个同条件窗口试验，保留出界前后原帧，而后比较两者的 dt、接触深度、静态墙几何和首次异常体。宿主可以使用真实设备事件间隔、顺序与静态 AABB 重放相同场景，作为原求解链的补充控制。

## 设备首个异常帧

第二次原局用原放入按钮连续放入约 18 秒，并观察原世界后暂停。世界步进观察器传原实参给原 `World.step`，只记录调用前后状态。帧环缓存包含截至首个报警的 60 帧。该局仍在修订号 600，未结算。静态墙和触发线均具备正尺寸，左右内侧约 `5.37794` 与 `12.41442`，底面约 `-9.64211`。[设备原日志](offline-historical-mini2-report.txt) [观察器](../build/codex-resume-20261208/mini2-native-first-failure.lua)

| 原帧 | `dt` 秒 | 活动接触 | 最大绝对速度分量 | 最大绝对法向冲量 |
|---|---:|---:|---:|---:|
| 79566 | 0.03333333135 | 28 | 0.212558 | 见原帧记录 |
| 79567 | 0.13333332538605 | 27 | 0.996527 | 6.170510 |
| 79568 | 0.0000099999997473788 | 24 | 4157.927646 | 16441.534354 |

`nativeDelta` 在 79568 帧与 `dt` 相同，`timeScale=1`。该帧前后均有同一组 14 个活动 body，刚体 47 由 `(vx,vy)=(0.287231,-0.996527)` 变为 `(-2732.508805,4157.927646)`，速率约 4975.44 世界单位/秒。原圆对 `43_&_47` 的 `overlap=0.09286707`，扣除 `collisionSlop=0.01` 后初始纠偏 `depth/dt≈8286.71`，法向累积冲量 `-4970.92`，法线含向左和向上分量。墙对 `1_&_55` 的初始深度约 `0.02577530`，除以该帧 dt 得约 `2577.53`，最后法向累积冲量 `-16441.53`。单个接触的偏置经过相邻接触和 10 次迭代传递，录像中原正常堆叠与晚期集体越界可以由此连接。现场确认了异常速度的生成点。Unity/模拟器为何在较长一帧后供给 10 微秒仍未定位。[设备首次失效记录](../build/codex-resume-20261208/mini2-first-physics-failure.json) [原纠偏与冲量](game-source-134405/Arbiter.lua#L151)

## 原字节码逐帧重放

宿主导入设备记录的五个静态体 AABB、顶点、法线，以及 79567 帧前 14 个活动圆的顺序、坐标、速度、角速度、radius、center、AABB 和睡眠位。连续以现场原 dt 调用两次 `World:step`。两帧的 arbiter 数量、顺序与 ID 全部吻合。首个异常帧最大绝对位置误差 `7.27×10⁻¹³`、速度及角速度误差 `3.58×10⁻⁸`、法向及切向冲量误差 `1.08×10⁻⁷`。记录中的 `last` 因数组型读取为空，该字段由原步进从已保存的帧前状态重建。无出生或移除发生在所核对的两帧，宿主恢复的速度和冲量由原求解链直接产生。重放覆盖异常发生前后一帧，随后多步宿主稳定性测试仅覆盖求解链，未模拟 UI 手势、后来合成或结算。[重放探针](../build/codex-resume-20261208/mini2-physics-host/replay-failure.lua)

从首个异常帧的同一只读快照独立恢复多次，只改变输入 dt。约 10 微秒、0.1 ms、0.25 ms、0.5 ms、1 ms、2 ms 的最大绝对轴速度分别为 `4157.93`、`415.54`、`166.05`、`82.88`、`41.29`、`20.49`。证据支持挡住亚毫秒量级的极小步，1 ms 可以作为覆盖当前故障的局部候选阈值。其他接触深度和任意帧序列仍有自己的稳定范围。[重放探针](../build/codex-resume-20261208/mini2-physics-host/replay-failure.lua)

## 延迟极小步的对照与边界

同一现场坏帧前恢复原刚体。原路直接模拟 10 微秒及正常 dt，候选路先积攒 10 微秒，在下一正常帧一次把总时间传给原 `World:step`。两路随后再运行各 120 个相同步长，累计有效秒数相等。统计在静态墙的整体外沿之外出现的刚体帧样本。[重放探针](../build/codex-resume-20261208/mini2-physics-host/replay-failure.lua)

| 下一帧 dt | 原路最高绝对轴速度 | 守恒并步最高绝对轴速度 | 原路出界样本 | 守恒并步出界样本 |
|---|---:|---:|---:|---:|
| 1/120 秒 | 4157.93 | 6.3310 | 1313 | 0 |
| 1/60 秒 | 4157.93 | 2.7570 | 1677 | 0 |
| 1/30 秒 | 4157.93 | 1.0419 | 1689 | 0 |
| 0.13333332538605 秒 | 4157.93 | 3.2222 | 1693 | 0 |

从同一设备快照跑原路径和候选 1 ms 局部守恒门控。对于无积攒的 1/120、1/60、1/30 和 0.13333332538605 秒，四组各 120 帧的实参 IEEE-754 字节和逐帧刚体、AABB、接触法线、接触深度及冲量打包完全相同。小帧 `10µs、0.2ms、0、0.3ms` 连续出现时暂未推进求解，随后与一帧 `1/60` 合成 `0.017176666666414` 秒，结果与原方法直接调用该有效 dt 逐字节相同。[重放探针](../build/codex-resume-20261208/mini2-physics-host/replay-failure.lua)

候选改动可放在历史模式创建的原世界实例，保持原控制器、World、重力、随机与得分回调。仅在存在待积分极小时间时改变传给该实例原 `step` 的参数。待积攒的时间绑定同一实例，暂停保留，关局销毁，重开从零开始。原控制器计时仍按 Unity 的输入帧推进，物理可能被推迟至下一正常帧。连续小帧累积很久的处理需要明确：严格等待下一正常帧符合当前小序列设计，但没有累计时间的上界。如果要覆盖持续异常，可以在积攒达到 1 ms 时调用一次原步进，将待积分上界约束在 1 ms 内。这是独立边界选择，需用长串小帧和原自然结束流程另做对照。大步长目前按原实参保留，设备本次先前的 133.33 ms 帧单独没有触发异常。

在原 Activity2 到 `Arbiter` 的实际路径未找到最小 dt 保护。相同项目中的 Activity11 在 `FixedUpdate` 使用 `Time.fixedDeltaTime`，Activity6/8/30 将固定步长分迭代。那些是各模式原调度，不能代表 Activity2 的官方规则。现场候选验收应保留一轮同设备原放入流程，记录实际进入 Unity 和原世界的 dt，证明出现极小原 dt 时原求解收到守恒归并的步长、作物保持场内，再单独验证自然结束、原分值和提交链。[Activity11 固定更新](game-source-134405/Activity11_MiniGameController.lua#L1580) [Activity6 分步](game-source-134405/Activity6_MiniGameController.lua#L1303) [Activity8 分步](game-source-134405/Activity8_MiniGameController.lua#L834) [Activity30 分步](game-source-134405/Activity30_MiniGameController.lua#L837)
