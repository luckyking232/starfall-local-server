# 霜冻通关索引重启隔离

- 基线 `8f54dcd025d91b5b2ad274762b3f72af0ec0c95a`
- 修复提交 `e154a348fc0a9512a2d60a06797e8e392ade8cdd`
- 提交范围 `patches/lua/OfflineBattle.lua`、`tests/lua/offline_frost_test.lua`

## RED

使用现有霜冻回归的原版配置和战斗内核生成 `50190001` 的胜利结算。结算结束时通用索引没有霜冻项。按现有启动顺序以独立存储副本初始化战斗和霜冻模块，通过本地 Lua 观察到 `fresh frost restart string key: expected nil, got true`。在改动生产代码前，以包含整数和字符串污染键的独立副本单跑旧档用例，观察到 `legacy frost index string key: expected nil, got true`。

## 修复与范围

启动迁移使用原配置 `BaseStage.chapter_type` 确认归属，配置缺少该值时读取现有 `stageInfo.sceneType`。对已确认归属场景 8 的现有记录，清理该关的整数及字符串 `passedStages` 项。主线 `50110307` 的两种索引保留，旧爬塔胜利 `50120101` 仍会回填。自动化回归逐项比较场景、章节、`stageInfos`、霜冻积分、高分、层数、目标状态、战斗及领奖回执和已领道具，并验证再次初始化、战斗重放和领奖重放。重放保持存储版本号。

## GREEN

- `python -B -m pytest -q --basetemp=build/pytest-frost-isolation tests/test_offline_frost_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_bootstrap_lua.py` → `8 passed in 3.42s`
- `python -B -m pytest -q --basetemp=build/pytest-frost-isolation` → `201 passed in 68.33s`
- `git diff-tree --check e154a34^ e154a34` → 退出码 0

普通沙箱启动本地 Lua 返回 `WinError 623`，受控权限下重跑了相同的测试命令。此次验证使用自动化测试档，设备冷启由主代理另行处理。后四关、扫荡与探索地图入口仍待逐项验证原版规则。
