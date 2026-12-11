# 原警告框暂挂文案修复

## 设备证据与改动

旧版本的徽章随机强化提示在 alpha 为 1 的稳定采样中，`WordTxt` 的 `textWidth` 为 665，父容器宽 448，文字裁切可见。Bootstrap 把 `_offlineDisabledReason` 原样交给 `FloatTipsUtil.ShowWarnTips`。本次从提示来源缩短 19 条文案，保留断点和处理状态。证据见 [设备日志](/<WORKSPACE>/starfall-offline/outputs/offline-bag-device-report.txt:109) 与 [旧版截图](/<WORKSPACE>/starfall-offline/outputs/device-codex-badge-warning-stable-sample.png)。

| 文件 | 原提示 | 新提示 | 字符数 | 语义依据 |
| --- | --- | --- | --- | --- |
| OfflineBadges.lua | 徽章经验正好达到升级门槛，原服在等值时是否升级仍待核对，本次暂挂 | 「徽章经验正好达到升级门槛，规则待核对」 | 18 | 经验恰等升级门槛时，原服是否升级仍待核对。 |
| OfflineBadges.lua | 徽章升级会随机新增副属性，原服抽选方式及初始属性等级仍待核对，本次暂挂 | 「徽章随机新增副属性，原服规则待核对」 | 17 | 随机新增与随机强化是不同成长节点。新增的原服抽选和初始等级仍待核对。 |
| OfflineBadges.lua | 徽章升级会随机强化副属性，原服抽选方式仍待核对，本次暂挂 | 「徽章随机强化副属性，原服抽选待核对」 | 17 | 随机强化的原服抽选方式仍待核对。 |
| OfflineBag.lua | 该自选角色转换的实体奖励创建及重复转换尚未实现，暂挂待验收 | 「礼包的实体奖励发放待实现」、「自选角色转换的实体奖励发放待实现」、「章节奖励的实体奖励发放待实现」 | 12／16／14 | 礼包（12 字符）、已有角色转换（16 字符）和章节奖励（14 字符）共用此分支。实体创建和重复转换尚待实现。 |
| OfflineBag.lua | 限期奖品的原版到期戳生成规则缺证据，暂挂待集中核对 | 「限期奖品到期时间的计算规则待核对」 | 16 | 限期物品的新奖励到期时刻起算规则待核对。 |
| OfflineBag.lua | 多份自选角色的逐份转换规则缺证据，暂挂待集中核对 | 「多份自选角色逐份转换规则待核对」 | 15 | 多份自选角色的逐份转换顺序与补偿待核对。 |
| OfflineBag.lua | 自选角色首次发放的原版初态及通知缺证据，暂挂待集中核对 | 「自选角色首次发放的初态与通知待核对」 | 17 | 首次从自选礼包发放角色时的初态和通知待核对。 |
| OfflineBag.lua | 原版随机掉落池225…缺少分配表与抽样证据，暂挂待集中核对 | 「随机掉落池缺分配表及抽样规则，暂挂」 | 17 | 随机礼包的 225… 掉落池缺分配表及抽样证据。 |
| OfflineBag.lua | 原版兑换掉落池225…缺少奖项与权重证据，暂挂待集中核对 | 「兑换掉落池缺奖项和权重，暂挂」 | 14 | 兑换的 225… 掉落池缺奖项条目和权重证据。 |
| OfflineBag.lua | 此类券的权益消费与发放链尚未实现，暂挂待验收 | 「此类券的权益消费与发放待实现」 | 14 | 相关券的权益消费和发放尚待实现。 |
| OfflineBag.lua | 该物品没有已核对的离线使用规则，暂挂待集中核对 | 「此物品的离线使用规则待核对」 | 13 | 尚未核对该物品的离线使用规则。 |
| OfflineBag.lua | 当前原版物品表没有出售单价，暂挂待集中核对 | 「原版物品表缺出售单价，暂挂」 | 13 | 物品配置没有提供出售单价。 |
| OfflineChapterRewards.lua | 章节体力奖品的结算规则缺证据，暂挂待集中核对 | 「章节体力奖品的结算规则待核对」 | 14 | 章节体力奖品的结算规则待核对。 |
| OfflineChapterRewards.lua | 章节账号经验奖品的结算规则缺证据，暂挂待集中核对 | 「章节账号经验奖品的结算规则待核对」 | 16 | 章节账号经验奖品的结算规则待核对。 |
| OfflineChapterRewards.lua | 仅支持主线章节奖励，其它场景的通关与领奖规则暂挂待验收 | 「非主线场景的章节通关和领奖待验收」 | 16 | 其它场景的章节通关资格与领奖路径仍待验收。 |
| OfflineSeals.lua | 成功率低于100%的印章合成尚待核对原服抽样规则 | 「成功率低于100%，合成抽样待核对」 | 17 | 成功率不足 100% 的合成缺原服抽样规则。 |
| OfflineSeals.lua | 合成将消耗最后一枚已佩戴印章，尚待核对原服处理规则 | 「最后一枚已佩戴印章的消耗规则待核对」 | 17 | 合成耗尽最后一枚已佩戴印章时的处理规则待核对。 |
| OfflineSeals.lua | 大印章首次成长尚待核对原服开启条件和初值 | 「大印章首次成长的开启条件和初值待核对」 | 18 | 大印章首次成长的开启条件与初值待核对。 |
| OfflineSeals.lua | 大印章首次增幅尚待核对原服开启条件和初值 | 「大印章首次增幅的开启条件和初值待核对」 | 18 | 大印章首次增幅的开启条件与初值待核对。 |

以上是源码字符数，包含标点和 ASCII。最长为 18 个字符，动态前缀展开后的最大长度为 16。`待核对` 表示该证据边界下的请求继续暂挂，`待实现` 与 `待验收` 区分实现进度。完整规则依据见 [缺证台账](/<WORKSPACE>/starfall-offline/docs/original-rule-gap-register.md)、[单份角色转换记录](/<WORKSPACE>/starfall-offline/outputs/codex-owned-card-choice-reward-report.md) 与 [章节奖励记录](/<WORKSPACE>/starfall-offline/outputs/codex-mainline-chapter-rewards-report.md)。

## 聚焦测试

```powershell
python -B -m pytest -q tests/test_offline_seals_lua.py tests/test_offline_seal_ui_lua.py tests/test_offline_bag_lua.py tests/test_offline_badges_lua.py tests/test_offline_chapter_rewards_lua.py tests/test_offline_bootstrap_lua.py tests/test_rpc_coverage.py --tb=short --basetemp=build/pytest-unavailable-reason-fit-focused
```

普通沙箱在启动 Lua 子进程时返回 `WinError 623`，退出码 1。受控权限原命令重跑，退出码 0，`92 passed in 8.17s`。覆盖印章与原窗口、背包、徽章随机及等值边界、章节奖励、Bootstrap 及覆盖分类。保留既有语义断言、拒绝零写、消费者及 `-1000` 验证。

## 完整标准测试

```powershell
python -B -m pytest -q --tb=short --basetemp=build/pytest-unavailable-reason-fit-full
```

使用受控权限，退出码 0，`273 passed in 68.76s (0:01:08)`。

## 提交与自审

`e4392704c64523bb2e641b66b132fe14c464b4b0`，`Fit offline refusal reasons inside the warning`。提交的四个文件均为 Lua 源码，共 19 处提示字符串替换。逐行核对了非提示代码及三个共享奖励来源的实际展开。任务文件和提交范围的 `git diff --check` 均退出 0。全工作树检查另有根 `STATE.md` 的既有尾部空白，由主代理管理。

原警告时序、UI、资产、费用、分类、独立错误回调和 `请分批使用` 的诊断仍沿用基线。待主代理在不可变包上通过原按钮，测量新文案的 `textWidth` 与父容器宽度，并查看稳定截图。字符数检查只是本次文案的长度核对。

## 独立复审后的两处文案补充

续提交 `6986cf62af9b8ef42ca586634fc187f297594d1b`。下表两处替换上面的初版文案。

| 分支 | 初版短句 | 复审后文案 | 字符数 |
| --- | --- | --- | --- |
| 徽章随机新增 | 徽章随机新增副属性，原服规则待核对 | 随机新增副属性，抽选与初始等级待核对 | 18 |
| 礼包实体奖 | 礼包的实体奖励发放待实现 | 礼包实体创建与重复转换待实现 | 14 |
| 自选角色转换中的实体奖 | 自选角色转换的实体奖励发放待实现 | 自选角色转换实体创建与重复转换待实现 | 18 |
| 章节实体奖 | 章节奖励的实体奖励发放待实现 | 章节奖励实体创建与重复转换待实现 | 16 |

徽章新增提示补回原服抽选方式及初始属性等级。共享实体奖励提示补回实体创建及重复转换，沿用三种奖项来源。三处现有背包、自选角色和章节测试改为匹配「实体创建与重复转换」，零写、回包和消费断言继续验证原行为。

```powershell
python -B -m pytest -q tests/test_offline_badges_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_bag_lua.py tests/test_offline_chapter_rewards_lua.py --tb=short --basetemp=build/pytest-unavailable-reason-fit-review
```

受控运行退出 0，`52 passed in 4.48s`。续提交范围 `git diff --check` 退出 0。上节全量结果对应初版提交。本次依据复审分派执行以上聚焦回归。原框宽度待主代理实机核验。
