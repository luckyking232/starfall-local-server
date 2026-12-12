# 底包程序与资源分仓迁移执行计划

> **For agentic workers:** Use subagent-driven-development for bounded implementation tasks, with independent review; execute the already authorized migration and publication without another approval question.

**Goal:** 底包程序与重建信息入主仓库，AB／assets 保留资源子模块，构建与迁移前逐字节一致的 APK，并经 test → main 发布。

**Architecture:** 保留原 apk-directory-v1 manifest 和恢复算法，由确定性逻辑路径将读取绑定到主侧／资产侧；资源 inventory schema 3 只列资产侧，锁定主 manifest 身份。旧 schema 1／2 继续支持。

**Tech Stack:** Python 3.13 标准库及现有锁定依赖、原 Lua／Android 工具、普通 Git 子模块、GitHub PR／CI。

## Global Constraints

- 采用已确认规格：[迁移设计](../specs/2026-12-12-base-program-migration-design.md)。
- 主侧 850 原文件／210027675 B；资源侧 20815 声明输入／4141645155 B；原文件字节及冻结版本不变。
- 主 manifest 的身份保持 `(8777034, 34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93)`。
- 原 APK `(1703386193, ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad)`；未签名 standalone `(4194644518, 3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a)`。
- 不改游戏／seed／原资源内容；不覆盖现有签名候选；不改代理／WSL设置或扩权限；凭据只用既有安全存储，不能写入日志／Git。
- 资源／源码保留历史；子模块仍为 resources/game；不重复下载大资源；主侧Git属性保留二进制和CRLF。

## Task 1: 双来源 APK codec

Files: `tools/apk_directory.py`, `tests/test_apk_directory.py`。

Interfaces: `verify_directory/restore_apk(..., asset_root=None, expected_manifest_identity=None)`；`read_manifest/input_inventory(..., expected_manifest_identity=None)`；`asset_input(relative)` 使用且仅使用 `apk/assets/`、`bundles/` 分类。CLI restore `--asset-root`。

- [ ] RED：复用合成 ZIP 独立 oracle，将程序／metadata／manifest 与资产文件分到两个临时根；新 API 恢复和验证应尚失败。
- [ ] GREEN：统一全部读取（元数据、catalog/index、bundle、视频、普通载荷）到固定绑定，不按存在性回退；两个物理文件集合精确验；清单身份先验后解析。
- [ ] 覆盖任一侧缺失／损坏／错误归属／多余文件、主清单被改、重叠根、重定向／别名、输出撞任一根、存在输出保留、失败不发布；原单树／导出回归保持。
- [ ] Run: `.local/onboarding-validation/venv/Scripts/python.exe -X utf8 -m pytest -q -rs tests/test_apk_directory.py`；记录 red/green 与独立评审。

## Task 2: schema 3 准备与构建输入保护

Files: `tools/prepare_resources.py`, `tools/project_inputs.py`, `tools/build_packed.py`, `tools/compose_packed_runtime.py`, `tools/build_site.py`；对应 `tests/test_prepare_resources.py`, `test_build_packed.py`, `test_packed_runtime.py`, `test_progress_site.py`。

Interfaces: `_prepare_inputs(..., base_root=None, expected_manifest_identity=inputs.APK_MANIFEST_IDENTITY)`；`_verify_inventory` 按 schema 3 读取主 manifest、资源侧集合及冻结侧；`inputs.base_root()`／`BASE_ROOT` 和 `APK_MANIFEST_IDENTITY`；实际 inventory SHA 由根生成后固定。

- [ ] RED：合成 schema3 inventory（files只有资产和frozen），原主manifest锁，双根还原／cache hit／cache repair，默认旧实现应失败。
- [ ] GREEN：旧 schema1/2 保持；新 schema3 全量核两根／manifest pin／冻结输入后才用缓存；缓存失效写临时 APK、验证后原子发布。
- [ ] reference 输出根及每个模块、cache 根及目标、packed／stub／compose／site 输出均保护双源，包含环境入口链接与发布前路径复查。
- [ ] 覆盖主 manifest/程序与资源任一损坏、正确缓存不能掩盖错误、清单换发、混版、分区串项、缓存／参考／构建输出碰撞／别名、源输入原字节保持；不增加当前运行层行为。
- [ ] Run: 上述5个测试模块的定向轻量用例，再跑现有源码CI同范围；记录平台skip与受控复跑。

## Task 3: 原文件迁移、清单及属性

Files: 新 `base/official-build23/**`、`.gitattributes`、资源仓库 `inventory.json/README.md/.gitattributes` 及被移出的已核文件；主 `project_inputs.py` 的固定SHA／gitlink。

- [ ] 保存源main/test/资源pin、原manifest/inventory、候选APK身份；保留旧Git对象和本地回退信息。
- [ ] 验主侧目标路径都在工作区、源文件匹配原清单；复制850文件并逐SHA通过，再逐项移除资源侧对应文件和已空目录；不执行递归清理。
- [ ] 资源 schema3 officialApk 增 manifestSize/manifestSha256，files 精确20815行；主 manifest 原字节保持；按固定分类合并身份后完整覆盖旧21665逻辑输入。
- [ ] 主 `/base/** binary -filter`；对850个Git blob和工作树逐项大小/SHA验证，七个含CRLF文件不变；frozen子树Git diff为空。
- [ ] 新资源版本先公开固定提交，再更新主gitlink/锁；各仓库临时分支经PR→test→main，保留原历史与旧tag，不force。

## Task 4: 文档与复现

Files: `README.md`, `AGENTS.md`, `docs/developer-guide.md`, `docs/build.md`, `docs/collaboration.md`, 新 `docs/base-program-migration-acceptance.md`，现有目录化／研究／证据页的当前入口说明，`STATE.md`。

- [ ] 明确主base／资源base两物理目录、schema3、子模块克隆／更新、独立restore的asset-root与正式prepare示例；旧tag schema2属于历史基线。
- [ ] 程序材料仍原二进制，不把生成APK／签名私钥／视频上传；说明普通Git历史和浅子模块的行为。
- [ ] 当前构建手册写明两源输入锁／缓存验证、相应失败保护和原APK／unsigned一致性证据；历史设备范围保留。
- [ ] 相对链接／锚点、PowerShell示例解析与静态网站构建通过；旧研究／任务清单不虚增完成的玩法。

## Task 5: 全量验收与发布

- [ ] 全新输出目录／空缓存从固定两源prepare，43参考从frozen生成；原APK与迁移前有效原件逐字节比较／SHA一致。
- [ ] 原样compose后完整packed --build到独立新目录，unsigned大小/SHA／全部非签名条目与迁移前一致，runtime byte128和原DEX／lib保持。
- [ ] 在隔离检出中从源＋资源gitlink复现prepare／完整测试／必要构建，避免依赖维护者旧兄弟目录和缓存；复用本地已验对象，匿名检查新远端固定提交可达。
- [ ] 完整回归、源码CI同范围及独立最终评审通过；若重新签名则仅用既有证书生成新路径并检查一致性，设备验收只按实际范围报告。
- [ ] PR→test Squash、test push checks、同仓test→main Merge、main checks、Pages source与部署检查；两仓远端引用及固定gitlink核验。
- [ ] STATE／本地验收回执保存最终SHA、PR／CI／Pages、产物身份与未检范围；最终给目录、验证结论和协作入口。
