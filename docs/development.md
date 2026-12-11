# 开发与验证

## 电脑端

Python 3.11 或更新版本，无运行期 pip 依赖。

```bash
python tools/check.py
python tools/run_server.py --demo
python tools/run_server.py --data-dir .local/server --slot demo --port 8801
```

`--demo` 每次在相同槽执行一次真实协议升级，不会重置进度。开发规则 `synthetic-v1` 使用合成角色900001/900002、经验材料910001/910002和金币910003；它们不宣称对应原服数值或可直接在原游戏内显示。

默认数据库在`.local/server/state.sqlite3`。新槽只创建一次夹具；材料耗尽后保留现有结果，测试新槽用明确的新`--slot`。不要把开发槽导入个人账号或用它替代原始归档。

常驻CLI还启动同核本地更新HTTP服务，实际端口与就绪状态在启动JSON的`update`字段中。资源目录为`<data-dir>/resources`；原始清单及四份目录须匹配，不配置资源时返回503。`--demo`保留一次业务升级的原行为，不应覆盖正在运行的其他实例诊断。各常驻实例的诊断文件独立，Android平台桥的单实例文件另行管理。见[运行契约](contracts/runtime.md)。

## Android

见[Android说明](android.md)。App把同一`core/`源码打入APK，并通过JSON桥接启动真实本地TCP服务。自检经过相同帧、protobuf、dispatcher和SQLite事务路径；没有另一份UI演示业务。

开发APK支持Android 7.0/API24起、arm64-v8a/x86_64。自动化运行覆盖干净Android35 x86_64模拟器，实体机及其他版本仍需分别验收。CI产物为debug签名的开发构建，跨构建长期签名与无损升级尚未提供稳定发行保证。

## 扩展一个系统

1. 找到原入口、请求与消费方，明确字段事实、版本和缺证分支。在`docs/protocol.md`与runtime契约登记新消息。
2. 在领域目录添加规则与领域测试。原始配置需要独立版本化来源；不要把显示奖项当掉落规则。
3. 由应用层在一次事务里协调角色、库存、任务进度和首次回执。先测余额/材料不足、非法输入和故障回滚，再测成功。
4. 给协议层添加精确typed子集与合成golden，由gateway使用同一应用服务；通知必须对应已提交的状态。
5. 检查重复、不同payload同身份、重连/会话、异步通知、恢复和影响消费者。为原游戏增加实机验收证据时，保持它与基础测试分开。

## 当前明确的传输边界

基础gateway每条TCP连接生成一个开发会话，连接内的同序号重试恢复首次结果；新连接是新会话。原游戏重连后登录身份恢复、跨连接重送、SDK/网关协议与旧回包如何避免回滚，尚须ACCESS-01接入阶段设计与验证，不能由现有同连接去重推出。

原客户端角色/库存消费者并不都按syncKey自动丢弃旧结果。当前回执重放保证服务端不重复写入；原客户端缓存递送语义另验。

## 本地进度页

```bash
python tools/build_site.py --commit local --branch feature/my-task
python -m http.server 8000 --bind 127.0.0.1 --directory build/site
```

进度源在`progress/features.json`，每项有稳定编号、模块、负责人、状态、Issue/PR、依据和阻塞。已验证状态必须有证据；原客户端实机通过另需其独立条件。`main`通过检查后自动生成带具体commit/run链接的Pages。
