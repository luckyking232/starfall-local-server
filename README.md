# 星落单机版

当前可用本地账号打开原版主页、浏览成员与初始角色详情，并使用原返回、主页和快捷菜单。包名为 `dev.fallstar.standalone`，可与官方版并存。首次使用的本地账号是 UID 10001「单机玩家」，账号为 3 级以满足原导航门槛，初始角色为 1 级。

单机 APK 自带冻结资源，由原 xasset 在首次启动时自动准备。账号和存档保存在本应用目录。APK 移除了 `android.permission.INTERNET` 和 `android.permission.READ_PHONE_STATE`，保留首次 SDK 条款和中文／日文配音选择。战斗、抽卡、完整养成等系统仍待开发，当前遇到未实现的请求会明确返回失败。

## 获取源码和固定资源

**第一次参与开发请从[新开发者完整流程](docs/developer-guide.md)开始**，其中包含 Windows 命令、固定版本复现、资源准备、打包签名、MuMu 安装及两种权限模式的 PR 步骤。

准备认领功能时查看[开发任务清单](docs/development-tasks.md)：按依赖列出缺失系统、子功能和完成标准，配有[联动验收用例](docs/system-acceptance.md)及[原版依据与现状](docs/system-evidence.md)。负责人由参与者自行认领；清单中的待开发项不代表当前 APK 已支持。

完整构建需要约 4.35 GB 原始输入。资源子模块保存官方底包展开后的真实文件、完整 bundle、容器元数据和固定增量文件；准备工具逐项校验后，重建出与原件逐字节一致的官方底包。打包器以该底包为输入，生成独立的单机 APK。

先安装 Python 3.13。下面快速命令使用 Bash；Windows 请用[完整流程](docs/developer-guide.md)中的 PowerShell 命令，直接调用虚拟环境，无需激活脚本。

```sh
git clone --recurse-submodules --shallow-submodules https://github.com/luckyking232/starfall-standalone.git
cd starfall-standalone
python3.13 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m tools.prepare_resources
python -m tools.compose_packed_runtime
python -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua
```

已有源码仓库运行 `git submodule update --init --recursive --depth 1`。主仓库固定资源提交，不要使用 `--remote`。旧分段仍在资源历史中；浅取可避免首次下载完整旧历史，已经存在的完整克隆不会因此自动缩小。只跑源码检查可以先跳过子模块。工具配置、全量测试和本地签名见 [构建手册](docs/build.md)。

## 协作与验收

- 本次仓库改名、资源上传、干净克隆构建和远端门禁的结果见 [协作工程迁移与复现验收](docs/repository-migration-acceptance.md)。
- 当前目录化底包的格式、固定输入和验收范围见 [目录化接入验收](docs/directory-base-acceptance.md)。公开的[复刻进度页](https://luckyking232.github.io/starfall-standalone/)分别记录实现、本地检查和设备证据。
- 从 `test` 创建临时分支，经 PR 合入 `test`。验证后再从 `test` 提 PR 到 `main`。操作和功能验收要求见 [协作手册](docs/collaboration.md)。
- 正式打包与运行结构见 [运行合同](config/runtime-contract.json)。已有 MuMu 验收对应的历史签名包及验证范围见 [原主页验收](docs/standalone-home-acceptance.md)。近期进度见 [STATE.md](STATE.md)。
- 公开录像来源见 [研究视频索引](docs/research-videos.md)。自有代码采用 [MIT 许可](LICENSE)，署名和游戏素材归属见 [NOTICE](NOTICE)。
