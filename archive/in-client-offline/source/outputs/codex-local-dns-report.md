# 原客户端无上游 DNS 冷启动实施记录

- 初版任务 BASE `8bb64559894ae61a04318438359d7dc9f78c135c`
- 初版独立复审基线 `881607824c550586720816628de9d2eb5d689dd7`
- 初版生产 HEAD `82f50e20ba765ad8157d9c706fbccc530264f379`
- EDNS DO 修正 BASE `4e611ebddf7afec41758fb40b4c01f7be93718d1`
- 当前生产 HEAD `79e26488ce38a4b1d3856aa826d4e78c62553500`

初版施工期间的 `8816078` 只提交根的状态、计划及复审文档。已确认它相对初版任务 BASE 的 `companion`、`tests`、`tools` 无差异。生产提交后单独提交此报告，使报告能够引用固定的完整生产哈希。规格见 [本地 DNS 任务](../docs/superpowers/plans/2026-12-08-local-dns-cold-start-task.md)、[首检证据](codex-final-install-contracts.md)与 [EDNS DO 修正任务](../docs/superpowers/plans/2026-12-08-local-dns-edns-fix-task.md)。

## 本地 DNS 合同

| 项目 | 行为 |
| --- | --- |
| 地址 | VPN TUN `10.77.0.2/30`，登记 `10.77.0.1` 为 DNS。目标 A 返回虚拟地址 `198.18.0.1`，TTL=0。 |
| 白名单 | 按 ASCII 大小写不敏感精确比较 `elpis.17995cdn.com` 各标签。相似域、子域、标签内嵌点号、其他名称或非 IN 类得到 `REFUSED=5`。 |
| 目标类型 | IN A 返回一条 A。IN AAAA、HTTPS、SVCB 及其他目标类型返回 `NOERROR=0`、零答案。 |
| 标准查询 | 仅接受有界、单问题的标准查询。报文上限 4096 字节，展开的 QNAME 上限 255 字节，标签长度上限 63 字节。首个问题名称和 OPT 根标签只接受无压缩编码，循环指针、越界、截断、非法计数、坏长度和多余数据明确丢弃。 |
| 应答 | 保留 transaction ID、原始问题字节及 RD/CD，置 QR，RA/AD/AA 清零。A 记录用 `c00c` 引用原问题名称。 |
| EDNS | 允许一条根标签 OPT，校验选项边界。响应返回空 OPT，通告 1232 字节，仅回显查询的 DO 位，其余 EDNS 保留位清零。其他版本返回 `BADVERS=16`，低 RCODE 为 0，OPT 扩展 RCODE 为 1，响应 OPT 版本为 0。 |
| TUN | 响应的源 IP/端口为原查询的目的 IP/53，回复至原查询源 IP/端口。复用 IPv4 和 UDP 校验和构造。 |
| 观测 | 分别计数 `dnsA`、`dnsNoData`、`dnsRefused`、`dnsBadVersion`、`dnsMalformed`、`udpMalformed`、`nonDnsUdpDrop`。每种 DNS 结果只记前 3 条，合法报文日志带数字 QTYPE。服务启动与统计记录 `dnsUpstream=0`。 |

游戏模式和设备自检共用本地 DNS 应答器。过去的系统 DNS 探测、上游 socket、网络回退、流表、后台读取线程与 DNS 定时清理均已移除。设备自检直接向登记的本地 DNS 查询，核对 TUN 回包的 ID、问题和 A 地址后，以该地址跑原固定 SNI 的回环 TLS 流程。

VPN 继续按已有应用包名名单接管流量，TCP 443 仍由原 `TcpEngine` 逐流验证 `elpis.17995cdn.com` 的 SNI，通过后连接 `127.0.0.1:18443`。主机套件保留真实回环 TCP/TLS、非目标 SNI 和非 TLS 测试，新增 TCP 853 RST、非 53 UDP 丢弃测试。生产 diff 没有竞技 Lua、游戏资源或官方 APK。

## 初版基线 RED

在给定 BASE 的生产代码上，先加测试，从真实 `PacketDispatcher` 注入目标 A UDP 包，上游列表为空，socket factory 如被调用立即失败。测试期望 TUN 返回虚拟 A 金样。

```powershell
& 'C:/Program Files/Git/bin/bash.exe' companion/tests/run-host-tests.sh
```

普通沙箱首次运行在 MSYS `NtCreateDirectoryObject` 返回 `0xC0000022`。验证两处构建目标路径后，用原命令和原工作目录受控重跑。有效 RED 退出 1，运行耗时 4.65 秒，8 个套件通过、1 个套件失败、0 跳过。失败项为 `FAIL UdpDnsProxyTest -> java.lang.AssertionError`，栈指向 `testColdStartWithNoUpstream(UdpDnsProxyTest.java:49)`，断言消息为“无可用上游时，真实分发器应回送本地目标 A 应答”。

## 初版主机 GREEN

同一脚本退出 0，运行耗时 4.98 秒，10 个套件通过、0 失败、0 跳过。DNS 两个套件各有 4 个命名用例，覆盖原问题和 A 金样、大小写及精确名称、AAAA 和其他 QTYPE、EDNS0/BADVERS、畸形和压缩边界、真实分发器及反五元组、两层校验和、同源端口的并发 A/AAAA 和重复请求、分类计数及关闭后的行为。旧 `TcpEngineTest`、`SniExtractorTest`、`BridgeTlsServerTest` 均通过。

## 初版伴侣构建与签名

```powershell
& 'C:/Program Files/Git/bin/bash.exe' tools/build-companion.sh
java -jar tools/vendor/android-sdk/build-tools/35.0.0/lib/apksigner.jar verify --verbose --print-certs companion/build/dev.fallstar.offline.bridge.apk
```

固定 35.0.0 工具链的构建和签名核验均退出 0。构建在 10.00 秒时返回运行会话，后续读取已成功退出，工具未返回完整构建耗时。Java 编译报告既有的 `-source 11` 模块路径警告与 Android API 弃用提示。

| 项目 | 验证值 |
| --- | --- |
| APK 归档 | `<WORKSPACE>\starfall-offline\build\codex-local-dns-native\dev.fallstar.offline.bridge-82f50e20.apk` |
| APK 字节数与 SHA256 | 45,596 字节，`640bf0bb5ace7bea9406cf311901dda804706d02b34278d952eefc5c94851cdb` |
| 包名及版本 | `dev.fallstar.offline.bridge`，0.1 / versionCode 1，minSdk 26 / targetSdk 34 |
| 签名 | 单 RSA 2048 签名者，APK v2 和 v3 验证通过。签名证书 SHA256 `b458ed569783d5ffadb2502f93930011cf5b2e4e6bc0b53ddf7cea5b21220abb` |
| APK 内版本资产 | `assets/updateinfo.json` 534 字节，与 `resources/134405862109014364/updateinfo.json` 逐字节相同，SHA256 `455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836` |

构建脚本按既有流程从归档复制原始 CRLF 资产。标准测试后恢复了工作区中该受跟踪资产原有的 LF 副本，再次核验固定 APK 哈希及其原始 534 字节资产。APK 的 DEX 包含本地 DNS 应答、固定域和 TLS 回环符号，旧系统 DNS 探测、上游 provider 和读取线程符号已移除。

## 初版标准回归

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-local-dns-full
```

一次运行退出 0，`421 passed in 229.10s (0:03:49)`，0 失败、0 跳过。Java 主机脚本也由标准测试中的现有桥接测试覆盖。执行前核验 `companion/tests/build`、`companion/build` 及 `build/pytest-local-dns-full` 的绝对路径。

## EDNS DO 复审与修正

初版独立复审探针返回 `status=ANSWER queryDO=1 responseDO=0 OPT=00002904d0000000000000`，退出 1。初版金样也预期清除 DO。依据 RFC 6840 §5.6，响应 OPT 回显请求 DO，兼容解析器忽略响应的 DO。该复审观察来自纯 Java 报文探针，原客户端的冷启动行为由实机阶段验证。[初版独立复审](codex-local-dns-review.md) · [RFC 6840 §5.6](https://www.rfc-editor.org/rfc/rfc6840.html#section-5.6)

永久金样覆盖 A 查询的 DO=1 和 DO=0、请求携带的保留位和 DNS 头 AD 清零，以及 NODATA、REFUSED、BADVERS 的 DO 回显。修正只在 OPT 验证成功后用 `0x8000` 掩码读取 DO，并写入响应 OPT 标志字段。

### 修正前 RED

```powershell
$runPath = 'build/codex-local-dns-edns-fix'
javac -encoding UTF-8 --release 11 -sourcepath 'companion/app/src/main/java;companion/tests/java' -d "$runPath/red-classes" "$runPath/DnsResponderRedRunner.java"
java -cp "$runPath/red-classes" dev.fallstar.offline.bridge.tests.DnsResponderRedRunner
```

临时同包入口调用永久测试 `DnsResponderTest.run()`。编译及执行合计 1.21 秒，退出 1。断言 `DnsResponderTest.testEdns(DnsResponderTest.java:116)` 期望 `32768`，实际为 `0`。

### 修正后主机套件和独立探针

```powershell
& 'C:/Program Files/Git/bin/bash.exe' companion/tests/run-host-tests.sh
$runPath = 'build/codex-local-dns-edns-fix'
javac -encoding UTF-8 -cp companion/tests/build/classes -d "$runPath/probe-classes" build/codex-local-dns-review/EdnsDoProbe.java
java -cp "companion/tests/build/classes;$runPath/probe-classes" EdnsDoProbe
```

Java 主机套件在普通沙箱首次遇到 MSYS `NtCreateDirectoryObject` 的 `0xC0000022`。核对仓库内构建目录后，用原命令和目录受控重跑，退出 0，耗时 4.14 秒，`结果: 10 通过, 0 失败`，0 跳过。编译仍报告已有的 `-source 11` 模块路径警告。

复用原复审探针，编译及执行合计 0.93 秒，退出 0，输出 `status=ANSWER queryDO=1 responseDO=1 OPT=00002904d0000080000000`。本轮验证范围为 Java 主机全套、独立报文探针及重新构建验签。上节 421 项成绩对应初版。

### 修正后的伴侣 APK

```powershell
& 'C:/Program Files/Git/bin/bash.exe' tools/build-companion.sh
$apkPath = 'build/codex-local-dns-edns-fix/dev.fallstar.offline.bridge-b15e744344dfe80a198ef276a8a7a6b0ce396201ef7729d1e6ffbc1ed9fe50e2.apk'
java -jar tools/vendor/android-sdk/build-tools/35.0.0/lib/apksigner.jar verify --verbose --print-certs $apkPath
& tools/vendor/android-sdk/build-tools/35.0.0/zipalign.exe -c 4 $apkPath
& tools/vendor/android-sdk/build-tools/35.0.0/aapt.exe dump badging $apkPath
```

固定 Android 构建工具 35.0.0。构建及工作树资产恢复合计 6.67 秒、退出 0。验签、对齐核验及应用清单核验均退出 0。构建报告已有的 `-source 11` 模块路径警告和 `BridgeVpnService` Android API 弃用提示。打包后按备份恢复了原 LF 工作树副本，并核对工作树 SHA256 为 `a58d153559b7fa6b8174458de255d4b78e2b6aa68aed7f6327529dd13ee09afe`。

| 项目 | 验证值 |
| --- | --- |
| 只读 APK 归档 | `<WORKSPACE>\starfall-offline\build\codex-local-dns-edns-fix\dev.fallstar.offline.bridge-b15e744344dfe80a198ef276a8a7a6b0ce396201ef7729d1e6ffbc1ed9fe50e2.apk` |
| APK 字节数与 SHA256 | 45,596 字节，`b15e744344dfe80a198ef276a8a7a6b0ce396201ef7729d1e6ffbc1ed9fe50e2` |
| 包名及版本 | `dev.fallstar.offline.bridge`，0.1 / versionCode 1，minSdk 26 / targetSdk 34 |
| 签名 | 单 RSA 2048 签名者，APK v2 和 v3 验证通过。证书 SHA256 `b458ed569783d5ffadb2502f93930011cf5b2e4e6bc0b53ddf7cea5b21220abb` |
| APK 内版本资产 | `assets/updateinfo.json` 534 字节，与 `resources/134405862109014364/updateinfo.json` 逐字节相同，SHA256 `455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836` |

## 原 APK 实机待验

EDNS 修正的生产代码和签名伴侣 APK 已固定，等待原复审者核验修正。设备 VPN 自检、飞行模式与有链路无出口的无缓存原启、Android DNS 策略、新游戏 PID、实际本地 DNS 与 SNI/TLS 流量、原始版本 GET/200 以及进入原 Home 后的 UI 操作由实机阶段验证。工作期间没有操作 ADB、设备、hosts、系统 CA、代理、真实游戏服务或共享服务器。
