# 离线存档恢复验证

提交 `35174f184bf9f3d59b8190596d78436504c80e67`，基线 `b822a3004a323a32b4ce20c8ecdc2057ea7e83b6`。提交只包含 `patches/lua/OfflineProfile.lua` 和 `tests/lua/offline_profile_test.lua`。

旧实现仅检查主档是否存在，随后用它覆盖备份。主档被部分写入后，新实例可从备份恢复，但下一次保存会用损坏的主档覆盖备份。如果主档复制再次失败，重启便找不到有效档。清理异常也会覆盖原始复制错误，或将已写入的事务报为失败。

保存和导入现在只把通过现有 JSON 与存档结构校验的主档轮换为备份。写入失败后，下一次读取按重启时的主档、备份顺序恢复。临时文件清理在复制结果确定后独立执行。首次直接保存从有效主档或备份继续累加版本号。

## RED

工作目录为 `<WORKSPACE>/starfall-offline`。首次在普通沙箱运行聚焦 pytest，启动 Lua 子进程得到 `WinError 623`。受控重跑同一命令后进入 Lua 测试并以退出码 1 失败。

```powershell
python -B -m pytest -q tests/test_offline_profile_lua.py --basetemp build/pytest-profile-recovery
& 'C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe' '<WORKSPACE>/starfall-offline/tests/lua/offline_profile_test.lua' '<WORKSPACE>/starfall-offline'
```

直接运行 Lua 显示断言 `failed retry preserves the last good backup`。期望备份保留版本 5 和原事务回执，实际内容为 `partial-write`。扩充故障回归后复跑仍触发同一断言。

## GREEN

以下命令均在相同工作目录下以受控权限运行，退出码均为 0。

- 聚焦 pytest 命令复跑，1 项通过。
- profile、JSON、archive、bootstrap、battle、mail 和 gacha 专项，12 项通过。
- 完整标准测试，185 项通过，用时 61.75 秒。

```powershell
python -B -m pytest -q tests/test_offline_profile_lua.py tests/test_offline_profile_json.py tests/test_offline_archive_lua.py tests/test_offline_bootstrap_lua.py tests/test_offline_battle_lua.py tests/test_offline_battle_general_lua.py tests/test_offline_mail_lua.py tests/test_offline_gacha_lua.py --basetemp build/pytest-profile-recovery
python -B -m pytest -q --basetemp build/pytest-profile-recovery
git diff --check HEAD^ HEAD
```

回归覆盖健康主档的写入中断、恢复后再次中断、首次导入中断、首次保存的版本递增、内存与重启的版本一致性、原回执重放、后续重试和嵌套事务拒绝。测试也覆盖临时文件清理失败时的原始错误以及成功写入后仍可重放的回执。

验证使用真实 Lua 存档模块及现有内存文件系统。系统掉电持久性、多进程同槽并发写入和模拟器验收未在这项工作中验证。
