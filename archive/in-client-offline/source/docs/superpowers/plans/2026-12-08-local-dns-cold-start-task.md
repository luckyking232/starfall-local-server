# 原客户端无上游 DNS 冷启动 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 固定更新域名在设备内完成解析，消除原 APK 早于 Lua 的更新首检对上游 DNS 的依赖；继续保持官方签名客户端、原 TLS/SNI 门和原业务离线层。

**Architecture:** 复用现有 TUN 的 UDP 53 入口，以一个有界 DNS 报文解析/应答组件为白名单域名返回虚拟 IPv4 地址。游戏模式不创建上游 DNS socket。TCP 仍必须通过原固定域 SNI 才能连设备回环 TLS，DNS 不能赋予其他域名出网能力。

**Tech Stack:** 现有纯 Java core、Android VpnService、JDK/固定 Android 工具链、Java 主机测试、原 Android 客户端独立实机验收。

## Global Constraints

- 用户持续实施完整原客户端离线版，并要求“无主机无root无额外CA冷启动和最终安装导入验收”。本任务修一项具体冷启动依赖，不把它称整游戏或最终安装导入已完成。
- 当前路线是官方完整签名 APK、原 Data/AB（仅既有 LoginScriptList 外置引导例外）与独立伴侣；不修改官方 APK、原生库、系统 hosts、CA、代理或游戏规则，不另造客户端。
- 唯一目标域为 `elpis.17995cdn.com`，TCP 443 的原固定 SNI 检查、设备 `127.0.0.1:18443` TLS、原始 534 B updateinfo.json 保持。目标 DNS 解析是本地技术映射，不填公网 CDN IP，也不联络真实游戏服。
- 电脑可辅助正常安装与导入；无主机条件用于最终冷启动及运行，不擅增全程手机首装门槛。无需用户再次批准既定路线。
- 用户缺证分支暂挂：本任务不改任何玩法、配额、奖励、归档或支付规则，不接后台真实网络。
- 只允许一个生产实现者。根给定 BASE 后开始；实现者不操作 ADB/设备，不写 STATE/SDD，不收其他代理工作。先 RED 后实现，固定提交独立规格/质量复审后由根部署。
- 沿用项目现有 Java 与 Android 工具链，不为本任务下载新依赖。Windows Git/MSYS/WSL/Lua 权限失败按用户已给的同命令受控重跑规则处理，禁止 WSL shutdown 或环境重建。

## 已证原因与边界

`outputs/codex-final-install-contracts.md` 的“无缓存 DNS”节给出证据：原 C# CheckUpdate 先执行 UnityWebRequest，成功后才运行 `o` 关闭 Updatable；现 `UdpDnsProxy.onPacket` 对全部有效 UDP 53 建 protect 上游流。已有三次无电脑镜像冷启成立，但含实际系统 DNS 流，不能排除缓存或上游解析支持。源码锚点为 `BridgeVpnService.java:109–125,182–220`、`core/UdpDnsProxy.java:81–153`、`outputs/research/dis-flow.txt:1446`、`dis-all.txt:1904–1926`。不能将“每次冷启都查公网”当成既有结论。

现 TUN 地址 `10.77.0.2/30`，默认 IPv4 路由且仅允许指定游戏；非目标 TLS 原本拒绝。新本地 DNS 地址须与既有 TUN 地址及本机回环不冲突，建议以 `10.77.0.1` 注册。目标虚拟 IPv4 可用保留测试网地址（例如 `198.18.0.1`），由原 TUN 捕获并经 SNI 门回环；它不是公网目标。将地址及白名单集中在明确常量/参数，不在多个类复制不一致值。最终取值在报告和测试写明。

## Task 1: 本地白名单 DNS 和原服务接线

### 文件职责

| 文件 | 责任 |
|---|---|
| 新 `companion/app/src/main/java/dev/fallstar/offline/bridge/core/DnsResponder.java`（名称可按现有风格窄调） | 纯报文解析/应答。输入完整 DNS payload，校验问题和边界，输出可回送的 payload/明确不可处理状态，不访问 Android、socket、磁盘或时钟。 |
| `.../core/UdpDnsProxy.java` | 复用 IPv4Packet/UdpDatagram 过滤和反向五元组封包，调用本地应答组件并维护有界统计。删除或隔离交付游戏模式不再使用的上游线程/flow/failover代码，不保留自动上游回退。 |
| `.../BridgeVpnService.java` | 注册桥本地 DNS，构造本地应答代理；游戏模式和设备自检都不能为了目标域先外查。保留指定应用、TCP/SNI/TLS 和正常关闭行为。移除无实际使用的系统 DNS 探测和 protect-DNS 接线。 |
| `companion/tests/java/.../tests/DnsResponderTest.java`、`UdpDnsProxyTest.java`、`TestRunner.java` | 外部可解析的 DNS 金样、包校验和、无上游入口、真实 PacketDispatcher→DNS 的回包测试。原纯上游转发测试随生产职责变化更新，不靠保留死分支求旧测试绿。 |
| 最少受影响的 `SelfTest`、构建清单及现有 Python 检查 | 按真实调用适配，不扩张启动界面/安装器/服务生命周期重构。构建脚本若自动收集 Java，无须重复登记。 |

### DNS 响应合同

- 只接受有界的标准查询，保留原 transaction ID 与精确问题语义。校验 QR/opcode、问题数、QNAME 长度/标签、QTYPE/QCLASS、报文长度及附加区；恶意压缩循环、截断与越界不得阻塞或抛到 TUN 主循环。可以明确 FORMERR/拒绝不可支持的报文，不能把任意损坏内容当成白名单。
- 白名单域名按 DNS 名称大小写不敏感精确匹配；相似前后缀、子域、含多余标签和非目标域不匹配。标准尾部根标签正常处理。
- 目标 `IN A` 正常应答一条虚拟 IPv4。目标 `IN AAAA` 正常无数据，不能引出当前未转发的 IPv6 TCP。目标其他类型（含可能出现的 HTTPS/SVCB）有明确无数据/不支持策略，不能用整个目标域 NXDOMAIN 毒化后续 A 查询。
- 非目标域明确拒绝或无记录，报告实际 RCODE。游戏模式没有任何上游 socket、系统 DNS 回退或公网解析；其它应用不经过本 VPN，不能因此改它们的 DNS。
- 普通常见 EDNS 查询能获得有效、大小受控的应答；响应 ID、问题、数量、位标记和长度自洽。响应可不承诺完整递归 DNS 功能，保留真正支持的标志。小响应无需引入 TCP DNS 转发。
- 回包源 IP/端口取原查询的目的 IP/53，目标取原客户端 IP/端口，不能写死所有回复来源；IPv4/UDP 校验和正确。A/AAAA 并发、同端口多个 ID、重试和重复请求独立正确，无码表持续增长或后台 reader。
- 正常/拒绝/损坏/非DNS统计不混淆，日志可证明本地命中、目标类型及零上游，不刷大块 payload 或账户信息。周期 tick/closeAll 如仍为现有接口，可为准确的本地生命周期兼容，但不得伪造上游 flow。
- DNS 只让原客户端形成目标 socket，原 TCP 的固定 SNI 门仍逐流验证；非目标、无 SNI、非 TLS、非443及普通UDP维持原拒绝行为。

### 顺序与验证

- [ ] **Step 1 — RED。** 在真实 `UdpDnsProxy`/PacketDispatcher 入口构造冻结目标 A 查询，断言无需可用上游就收到带虚拟地址的合法 TUN 回包。基线应因只会尝试上游/无本地应答而失败，不能把缺 JDK、WSL 权限或网卡问题当 RED。记录命令和原输出。
- [ ] **Step 2 — 核心 GREEN。** 实现有界纯 DNS 组件和 wrapper。以独立金样/解析断言核对 A、AAAA、目标其他类型、大小写、相似域、非目标、截断、畸形计数/压缩、EDNS，至少一个并发 A/AAAA和同源端口不同ID例。
- [ ] **Step 3 — Android 接线。** 替换系统上游 DNS 注册与游戏模式 factory；确认没有实际 DNS socket 路径。用真实 PacketDispatcher 验 ID/问题与反向五元组、两层校验和，复用现有 TCP/SNI/TLS 相邻测试证明非目标仍拒绝。
- [ ] **Step 4 — 聚焦、构建和一次标准测试。** 用现有方式运行 `companion/tests/run-host-tests.sh`，准确记录套件数/用例结果；原有真实 socket 的回环 TLS/TCP 测试保持。用固定工具链运行一次 `tools/build-companion.sh` 并验 APK 签名/包名/原 updateinfo 字节，不下载依赖。随后一次 `python -B -m pytest -q --tb=short --basetemp=build/pytest-local-dns-full`。若后续仅文案或具体修复，按实际变更补必要范围，不机械重跑全套。
- [ ] **Step 5 — 固定交付。** 自审及 `git diff --check`，只显式提交任务文件与 `outputs/codex-local-dns-report.md`。报告给完整 BASE/HEAD、RED/GREEN命令输出、DNS字段策略与统计、地址常量、APK路径/哈希/签名、原功能保持证据和原生待验边界。别提交证书私钥、临时构建或其他研究/存档。

## Task 2: 独立复审及原 APK 冷启动（根负责）

- [ ] 固定 BASE..HEAD 生成一次 review-package，独立规格/质量评审覆盖精确白名单、异常有界性、无上游分支、A/AAAA/EDNS、源地址/事务一致和既有 SNI/TLS边界。实现者不重复自己的评审。
- [ ] 部署只替换已审伴侣 APK，保护当前游戏/全部档位和官方 APK，普通 UID2000、无 hosts/CA/proxy改动。先验证本地 DNS A/AAAA和目标 TLS 通过，再实点原游戏原冷启。
- [ ] 对“无缓存无上游”必须留下实际环境证据：新游戏 PID、停止旧服务/进程、系统解析策略、可用链路/出口状态与设备日志；用飞行模式和有链路但无出口分别验证。不能靠已有 CDN 缓存、主机 tunnel 或一次单元测试宣布通过。若平台无链路不建立可用 VPN/Unity不发包，记录具体卡点继续查，不给公网回退。
- [ ] 真正进入原 Home 并执行已交付原 UI 操作；同步核对本地 DNS、SNI、版本 GET/200、原始534B版本哈希、Bootstrap/enterHome。至少三次冷启并覆盖设备重启；保留原签名、64位 UID、业务档及旧事务回执。根完成后才标相应实机范围通过。
- [ ] 现有 MainActivity 固定1秒启动、部分初始化失败清理、停止/撤权/卸载和全新设备导入是最终独立验收项。本任务不得静默宣称这些已通过，也不为尚未实测的问题扩张成无关重构。

本项完成只证明原客户端首检 DNS 的本地路径；全新设备安装导入、所有玩法、全部历史活动、新档流程及最终清理仍沿原七阶段持续实施。
