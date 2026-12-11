# 星落单机版协作约定

- 开工前查看 [STATE.md](STATE.md)、[CORRECTIONS.md](CORRECTIONS.md) 和 [运行合同](config/runtime-contract.json)。当前支持范围见 [README](README.md)。
- 正式打包走 `python -m tools.prepare_resources`、`python -m tools.compose_packed_runtime` 和 `python -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua`。示例、签名和测试命令见 [构建手册](docs/build.md)。保留正式 packed 路径和早期 NativeActivity 路径各自用途。
- 通过主仓库锁定的 `resources/game` 读取固定输入，生成的底包、参考 Lua、构建产物和设备证据放在 `.local` 或 `dist`。资源更新时把资源提交及主仓库清单／子模块引用一起纳入验证。
- 临时功能分支经 PR 合入 `test`，验证后由同一仓库的 `test` PR 至 `main`。详见 [协作手册](docs/collaboration.md)。
