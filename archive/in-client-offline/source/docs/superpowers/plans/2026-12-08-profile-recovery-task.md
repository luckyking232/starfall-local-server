# 存档恢复保护实施任务

> 执行既定七阶段计划中阶段 0/3/7 的崩溃恢复要求，使用 subagent-driven-development、systematic-debugging、TDD 和 verification-before-completion。

目标：修复从有效备份恢复后再次保存失败会丢失最后有效副本的缺陷。保持现有 schema、64 位 ID、同步事务回执和旧客户端运行能力。

上下文：工程 <WORKSPACE>/starfall-offline；独立本地分支 codex/full-offline-continuation，基线 b822a3004a323a32b4ce20c8ecdc2057ea7e83b6。源码层负责原客户端的全部本地业务，资源/原 APK 不修改。现场验收由主代理负责。

修改范围：patches/lua/OfflineProfile.lua、tests/lua/offline_profile_test.lua，以及必要时同名 Python 测试入口。不得修改设备、其他业务模块、真实档、归档凭据或概率。不要读取整个总体计划。

接口：保留 new_store(slot)、load/save/import_text/export_text/revision/load_backup/settle_once/settle_battle 现有调用约定。现有 CS.System.IO.File 的主测试环境只有 Exists/ReadAllText/WriteAllText/Copy/Delete，Move/Replace 不保证可用。

- [ ] 写组合失败回归：有效旧档和事务回执 -> 主档损坏 -> 新实例从备份恢复 -> 保存时临时文件复制到主档抛错（包括部分写入）-> 再次新实例仍能恢复最后有效档及回执。
- [ ] 使用真实 OfflineProfile 和现有内存文件系统；先运行测试，保存准确 RED 命令及预期断言失败，不能将沙箱 WinError 623 作为 RED。
- [ ] 找到恢复来源与备份轮换的根因，最小化修改，不把坏主档覆盖唯一有效备份；覆盖首次直接 import_text（未 load）和健康主档写入失败。临时文件清理失败不能掩盖原始错误，也不能改变已承诺成功的数据。
- [ ] 检查失败后当前实例的内存 revision/事务与重启恢复一致；正常后续保存、正常轮换、嵌套事务拒绝等现有测试保持通过。
- [ ] 运行 profile/json/archive/bootstrap/battle/mail/gacha 专项，独立完整标准测试（需要 Lua/MSYS/端口；若普通沙箱报 WinError623、0xC0000022 或权限错误，请直接以受控权限重跑同一命令）。使用自己的 build/pytest-profile-recovery 临时目录，避免主代理基线目录。
- [ ] 自审并仅提交属于本任务的源码和测试。写报告 outputs/codex-profile-recovery-report.md，列 RED/GREEN、命令和结果、边界、提交 SHA。不得宣称整体游戏完成。

验收：组合崩溃测试证明最后有效备份不会被损坏主档替换；完整标准测试无代码失败；范围以本任务为限，后续需独立评审。
