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

## 边界

当前传输会话以单TCP连接为单位。跨连接的原游戏登录/重连、缓存旧回包、更新/SDK/网关和完全断网冷启仍属于ACCESS-01。开发包使用debug签名，稳定发行签名和无损升级另行建设。
