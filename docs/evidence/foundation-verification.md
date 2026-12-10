# 基础版本验证记录

所有开发数据均为synthetic-v1。原App及资源未接入、未修改。代码可作为后续业务实现的共同基础，未宣称原游戏已离线可玩。

## 测试与独立审查

- 协议三轮TDD：6、5、17项RED，初版28项GREEN。独立比对冻结协议13消息、64字段、8命令；本机另用独立protobuf实现双向交叉。
- 状态核心：9项应用、4项持久化RED→GREEN，包括真实SQLite故障回滚和双连接竞争。
- 独立规格评审通过。初次质量评审发现TCP合法帧与坏后缀合并时丢前缀，一项Important。由新实现者修复后30协议测试通过；原评审者穷举630种三段切分二审Approved，无新Critical/Important。
- TCP网关及JSON桥先有6+2项RED；加入坏后缀的真实升级集成检查后，本机Python3.13最终57项以`-W error`运行通过。桥接测试停止/重启验证角色、库存和同步键相同。
- 全分支复审又发现裸LocalServer并发stop/start可能复活旧连接。确定性真实accept屏障在旧实现收到-1004，修复使用独立生命周期锁及每轮停止信号后旧连接关闭、新连接正常；网关8项、全量59项通过。AndroidJSON入口原已串行，此修复补齐公开PC接口。
- 进度生成器5项RED→GREEN，覆盖重复编号、不完整状态、缺证验证、错误百分比、危险链接与输出转义。
- 另增加模板标记文字保真的RED→GREEN回归；当前进度生成器共6项。公开当前树移除机器本地目录信息，构建主按钮指向实际Actions流水线。

## Android真实RED

提交4938426故意不含尚未实现的Python平台桥。干净API35 x86_64模拟器实际构建并安装APK/testAPK，运行EmbeddedServerTest后因`ModuleNotFoundError: starfall_server.android_bridge`断言失败。

[运行48593737770](https://github.com/luckyking232/starfall-local-server/actions/runs/48593737770) · [Android作业](https://github.com/luckyking232/starfall-local-server/actions/runs/48593737770/job/149320447615)

后续aa50509提供真实TCP平台桥，[运行48594566239](https://github.com/luckyking232/starfall-local-server/actions/runs/48594566239)已实际全绿：Python3.11/3.13各57项，Android开发APK构建及干净API35模拟器的启动、原协议自检、通知停止、重启后状态保持均通过。最终PR/晋级/Pages结果随实测补记。本记录不会用前一次构建成功代替运行验证。

## 最终基础基线

独立复审批准的4eb0a5a，经PR #1进入test，再经[晋级PR #2](https://github.com/luckyking232/starfall-local-server/pull/2)进入main的8a9b2a1，文件树完全相同。[main运行48598228312](https://github.com/luckyking232/starfall-local-server/actions/runs/48598228312)七个作业全部成功：Python3.11/3.13各59项、Android构建与干净API35运行、进度校验、晋级门禁和Pages部署。

公开Pages首页及progress.json实际HTTP200，均标记main/8a9b2a1和上述构建。最终APK单次下载后在本机复核：36,532,612字节，包名dev.starfall.localserver、0.1.0(1)、SDK24/35、arm64-v8a/x86_64、APK v2开发签名通过。内嵌19个Python核心模块均与该main源码的编译结果一致。

APK SHA-256为`7c950333ce42135ef82c6f21fbf7c9d52bfb778807d111d43841fbea402969c4`，与CI随包SHA256SUMS一致。[基础预发布](https://github.com/luckyking232/starfall-local-server/releases/tag/v0.1.0-foundation)固定该构建，不把以后的文档更新误称为重新验收原游戏。

同一开发包随后安装到用户MuMu Android15/API35：实际界面启动、自检通过，角色和背包同步版本1→2。停止服务并强停本应用后重新冷启动、开服，40,960字节开发数据库逐字节相同；电脑经临时ADB转发向嵌入核心发真实角色/背包查询，读回角色等级2/经验20、材料39、金币195及两同步版本2。未再次升级来代替恢复读值，转发在查询后移除。此项验证宿主与合成开发状态，未把原游戏主页算入通过。

## 最新阶段范围

用户随后要求本阶段必须以离线账户进入MuMu原版主页。基础基线仍有效，但本阶段不能据此宣布完成；[原版接入记录](../access.md)另记实际阶段与阻塞。

## 使用边界

当前传输会话以单TCP连接为单位。跨连接的原游戏登录/重连、缓存旧回包、更新/SDK/网关和完全断网冷启仍属于ACCESS-01。开发包使用debug签名，稳定发行签名和无损升级另行建设。
