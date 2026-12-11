# 本地DNS的EDNS DO回显修复 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 关闭本地DNS独立复审的一项Important，保留无上游解析及原SNI/TLS后再验原APK。

**Architecture:** 在现有有界OPT解析中保存请求DO位，生成响应OPT时仅回显该位；其它保留位和DNS头AD继续清零。

**Tech Stack:** 现有纯Java DNS responder/金样、原Java主机测试和固定35.0.0 Android构建工具。

## Global Constraints

- 原 `2026-12-08-local-dns-cold-start-task.md` 全部约束保持。精确域、A虚拟198.18.0.1、AAAA/其它目标类型NODATA、无上游socket/回退、原SNI门/回环TLS/534B版本文件不改；不引入DNSSEC验证或玩法改动。
- 候选6983809/生产82f50e2仍Needs fixes，尚未安装。421标准、Java10/10是初版证据，不称本修复后全量或实机。
- 排在当前竞技三项修复者冻结之后，根另给BASE，单一生产所有者。不并发写生产，不触设备/ADB/网络/系统设置/其它报告/STATE/SDD/私档。
- 根已实取当前设备旧伴侣45595B、SHA256c949797d54ee1641b489ecac4ec12b16e46bfa1ce5ae83d60603ed95f0ebcd35作回退。候选45596B/640bf0bb只为未审初版不可变研究件，不能部署或覆盖它作为“同一候选”。新APK必须新哈希/记录。

## Task 1: 一项协议修复与必要相邻检查

读 `outputs/codex-local-dns-review.md`、`build/codex-local-dns-review/EdnsDoProbe.java`、原 `outputs/codex-local-dns-report.md`。原探针输出 `queryDO=1 responseDO=0`，当前测试金样固定清DO。根与reviewer均已核对 [RFC6840 §5.6](https://www.rfc-editor.org/rfc/rfc6840.html#section-5.6)：请求DO应回显，兼容客户端同时应忽略响应DO；该字段反例不是原APK启动失败的实机证据。

**Files:** `companion/app/src/main/java/dev/fallstar/offline/bridge/core/DnsResponder.java`、`companion/tests/java/dev/fallstar/offline/bridge/tests/DnsResponderTest.java`及确需的相邻测试；追加/澄清 `outputs/codex-local-dns-report.md`。

- [ ] **RED。** 把DO=1/0的期望回显加入现有永久金样/断言，记录初版的有效失败，不把环境错误当RED。复用review的纯Java最小探针作独立校验。
- [ ] **GREEN。** 有效OPT中取DO位；响应OPT仅复制DO。EDNS0正常A、NODATA、REFUSED和BADVERS路径一致，DO=0仍为0，其它EDNS保留位及头AD不复制。保留原RCODE、版本、UDP尺寸、长度和问题边界。
- [ ] **相邻检查。** 按现有方式跑一次Java10套主机测试及定向EdnsDoProbe，记录准确输出与耗时。仅Java位标志改变且全Java通过，不机械重跑421项Python标准；有新实际影响再扩测。脚本执行前核实它仅删除仓库内companion/tests/build和companion/build。
- [ ] **构建。** 用固定工具链重建并核验签名/原534B资产。构建脚本复制原CRLF资产后，像初版一样保全工作树原LF副本，不能混入纯换行diff；新签名APK保持原字节，报告写新bytes/SHA256/完整生产HEAD和证书指纹。不得下载依赖或提交私钥/构建物。
- [ ] **固定交付。** 自审、diff --check，只显式提交任务文件；原合同表修正为当前DO回显，并保留初版RED/GREEN及本轮复审/修复段，不能让旧清DO描述和当前结果矛盾。返回BASE/HEAD、定向/Java结果、新APK路径哈希和原机待验。之后停止生产修改。
- [ ] **同reviewer复核。** 根只打包本修复BASE..HEAD，请原reviewer核DO与金样及相邻行为；通过后根统一验原APK真实无缓存冷启。既有JDK模块路径/弃用警告列Minor，原启动固定1秒/失败清理等仍为独立原生gate，不扩成此修复重构。
