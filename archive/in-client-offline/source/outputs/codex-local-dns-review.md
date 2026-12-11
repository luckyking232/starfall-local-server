# 本地 DNS 冷启动独立复审

### 规格符合度

- ❌ 固定 BASE `881607824c550586720816628de9d2eb5d689dd7` 至 HEAD `6983809d97aa77f13c3818575bd2356c65dd0c2c`（生产 `82f50e20ba765ad8157d9c706fbccc530264f379`）有一项 EDNS 标志偏差。任务简报第 45 行要求常见 EDNS 查询得到有效且标志自洽的应答。请求 OPT 置 DO 时，`DnsResponder.java:175` 构建的响应 OPT 会清 DO。见 Important。
- ✅ `DnsResponder.java:48` 校验切片、DNS 标志和计数。`DnsResponder.java:96` 有界读取标签，拒绝首个问题中的压缩指针。`DnsResponder.java:113` 对每个标签按 ASCII 大小写不敏感比较并核对根标签的位置。`DnsResponder.java:85` 对命中的 IN A 返回 `198.18.0.1`，AAAA、HTTPS/SVCB 及其他 IN 类型返回 NOERROR 无答案，其他名称和类的 EDNS0 或普通查询返回 REFUSED。`DnsResponder.java:133` 校验 OPT 与选项边界，`DnsResponder.java:156` 保留 ID 和原问题并构建一致的区段计数。未知 EDNS 版本走 BADVERS。
- ✅ `BridgeVpnService.java:109` 登记 `10.77.0.1`，从第 111 行继续限制应用包名。第 166 行构造共用应答器。`UdpDnsProxy.java:35` 起的整条路径在内存解析和回包，没有上游 socket、回退、流表或 reader。`SelfTest.java:65` 向同一个登记地址发 UDP，第 110 行核对真实 TUN 回包，TLS 正向检查使用该回包给出的 IPv4。
- ✅ `UdpDnsProxy.java:83` 以原报文目的地址及端口为源回包，通过现有 IPv4/UDP 构造器生成校验和。`UdpDnsProxyTest.java:33` 经真实分发器检验两个目的地址对应不同响应源，第 47 行覆盖同端口并发 A/AAAA 不同 ID 与重试，第 151 行核对反五元组及两层校验和。
- ✅ `TcpEngine.java:135` 守住 443 入口，第 208 行继续逐流检查 SNI，第 239 行经连接器转发。`BridgeVpnService.java:150` 连接 `127.0.0.1:18443`，`BridgeTlsServer.java:65` 只在回环监听。固定包改动限于伴侣 DNS、相邻测试及实施报告。原 APK 和 Data/AB 的边界由变更文件清单支持，签名伴侣内的原 534 B 版本资产字节相等引用 `outputs/codex-local-dns-report.md:55`。
- ⚠️ 原游戏经 Android 系统解析器的路由、飞行模式和有链路无出口的无缓存冷启动、版本 GET/200 与原 Home 实际操作由任务 2 实机验收。`SelfTest.java:65` 覆盖发往 VPN 登记地址的实包，原 APK 的系统解析行为需单独留证。见任务简报第 61 至 64 行。

### 优点

- `DnsResponder.java:48` 与 `UdpDnsProxy.java:35` 分离 DNS 内容和 TUN 封包。单问题、单 OPT 和限制长度使读取终止边界清晰。每次应答独立，关闭和写回由同一监视器串行化，`UdpDnsProxyTest.java:118` 验证关闭后无回包。
- `DnsResponderTest.java:13` 的冻结金样逐字节覆盖问题回显、零 TTL 和虚拟 A。第 36 行测试大小写及非零偏移，第 59 行测试相似域，第 75 行起覆盖截断、压缩和 255 B 名称边界。`UdpDnsProxyTest.java:123` 测试 853 RST 和 443 继续交原引擎。

### 问题

#### Critical

无。

#### Important

- `companion/app/src/main/java/dev/fallstar/offline/bridge/core/DnsResponder.java:175` 的响应 OPT 丢弃请求的 DO 位。`companion/tests/java/dev/fallstar/offline/bridge/tests/DnsResponderTest.java:109` 用 DO=1 的请求，却在第 115 行规定回包清 DO。RFC 6840 §5.6 要求回显请求中的 DO 位，并要求解析器忽略响应 DO 以容忍旧实现。该偏差违反 EDNS 应答合同，现有金样会固定这项偏差。修复时只回显 DO 位，其余 EDNS 保留位和 DNS 头 AD 仍保持零，更新对应金样与实施报告。此探针只验证报文字段，真机兼容性由任务 2 验证。[RFC 6840 §5.6](https://www.rfc-editor.org/rfc/rfc6840.html#section-5.6)

#### Minor

- `outputs/codex-local-dns-report.md:47` 已记录构建的 `-source 11` 模块路径警告及 Android API 弃用提示。均为实施报告记录的既有构建输出。

### 定向核查

- 最小探针 `build/codex-local-dns-review/EdnsDoProbe.java` 使用现有主机编译的应答器类，输入单个目标 A + EDNS0/DO=1 的内存报文。实测 `status=ANSWER queryDO=1 responseDO=0 OPT=00002904d0000000000000`，预期回显 DO 的断言退出 1。探针没有设备、网络或全套测试依赖。
- 为确认封包和关闭风险，定向看了未改调用点 `IPv4Packet.java:31`、`UdpDatagram.java:17`、`PacketDispatcher.java:23` 及 `BridgeVpnService.java:308`。分发器交付的 IPv4 长度有输入上界，UDP wrapper 另核对 UDP/IPv4 载荷长相等并拒绝分片，停桥调用 DNS 的关闭状态。为确认本地 DNS 不绕过原 SNI/TLS 门，定向核对了上文列出的 `TcpEngine.java:208`、`BridgeVpnService.java:150` 和 `BridgeTlsServer.java:65`。主机全套、构建和标准回归引用实施记录。

### 评估

**任务质量：** Needs fixes

**理由：** 修复 OPT 的 DO 回显与对应金样后再进入实机验收。固定补丁中的本地白名单、无上游与原逐流 SNI/TLS 路径均符合任务约束。

## EDNS DO 修复复核

### 规格符合度

- ✅ 固定 BASE 4e611ebddf7afec41758fb40b4c01f7be93718d1 至 HEAD c619508aca4b5b7173ec0f5868231a493d37101f，生产提交 79e26488ce38a4b1d3856aa826d4e78c62553500。初版 Important 已关闭。DnsResponder.java:79 先验证 OPT，再于第 83 行用 0x8000 掩码取 DO。第 183 行写入响应 OPT 的旗标字段，保留位保持为零。第 168 行的 DNS 头掩码继续清除 AD，第 185 行的 BADVERS 扩展 RCODE 与版本 0 兼容。无 OPT 查询继续产生无 OPT 应答。[RFC 6840 §5.6](https://www.rfc-editor.org/rfc/rfc6840.html#section-5.6)
- ✅ 三文件修复包只涉及应答器、金样和实施记录。DnsResponder.java:88 起的应答选择沿用原精确域名及类型策略。本地无上游路径、反五元组及原逐流 SNI/TLS 仍适用初版审查结果。
- ⚠️ 原 APK 经 Android 系统解析器的无缓存冷启、飞行模式和有链路无出口、版本 GET/200 与原 Home 操作仍由任务 2 实机取证。

### 优点

- DnsResponderTest.java:109 起用带头部 AD 和全量 EDNS 标志的请求及固定回包验证 DO=1、AD 与保留位的处理。第 121 行单独覆盖 DO=0，第 127 至 136 行覆盖 NODATA、REFUSED 与 BADVERS，各断言同时核对原问题、计数、RCODE 和 OPT 字节。

### 问题

#### Critical

无。

#### Important

无剩余项。初版 DO 回显问题已修复，原探针结果和本轮永久金样一致。

#### Minor

- outputs/codex-local-dns-report.md:108 仍记录既有的 -source 11 模块路径警告与 Android API 弃用提示。

### 定向核查

- 实施报告第 83 行记录永久金样的 RED，DO 从期望 32768 得到实际 0，退出 1。第 94 至 96 行记录修正后 Java 10 个套件全部通过、0 失败、0 跳过，及原探针输出 queryDO=1 responseDO=1。421 项标准回归为初版成绩。
- 为区分等长的初版与修正后候选，独立只读核对当前归档，确认 45,596 字节、只读属性为真、SHA256 为 b15e744344dfe80a198ef276a8a7a6b0ce396201ef7729d1e6ffbc1ed9fe50e2。v2/v3 证书及 534 B 资产字节相等引用实施报告第 115 至 116 行。

### 评估

**任务质量：** Approved

**理由：** DO 回显修复符合合同，永久金样锁定各状态的报文语义。固定 APK 可进入任务 2 实机验收。
