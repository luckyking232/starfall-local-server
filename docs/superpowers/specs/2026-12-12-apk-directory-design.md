# 原底包目录化正式接入

2026-12-12。用户在审阅可行性结果后明确要求正式接入，并同步资源仓库、构建流程、开发文档及完整验证；本设计固化执行接口，无新增确认关口。

## 不变量

- 输出底包仍为 1,703,386,193B / SHA256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`，原六 DEX、38 库、签名和所有偏移由整包字节恒等保证。
- 正式 packed 构建入口保持，游戏运行层和已有存档保持原行为。未签名 APK 必须仍是 4,194,644,518B / SHA256 `3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a`。
- 原 AB 散文件、资源版本 `134405862109014364` / `A162.D415.O170.V6` 不变。普通 Git、公开、固定子模块、无 LFS/Release。
- 旧资源提交5e1ef9f和主仓库历史保留；原33段从新资源树移出，原本机文件移动到明确的本地备份，不重写远端历史。

## 目录与格式

资源仓库仍为 starfall-standalone-assets。`base/official-build23/` 包含 `apk/` 下原 APK 路径的真实文件、`bundles/` 下从原卷提取的完整 bundle、必要 ZIP 容器元数据和版本化 `manifest.json`。单个文件小于100MiB，不存定长分片或原压缩载荷副本。

manifest 声明格式 `apk-directory-v1`，包含原 APK 身份、压缩参数、原条目顺序／布局、各输入大小与 SHA256、原卷完整 bundle 映射及元数据文件。压缩使用 raw Deflate level9、memLevel8、default strategy；记录 producer 版本供诊断，以压缩条目和整包散列决定是否兼容，不单凭版本字符串宣称兼容。

`inventory.json` schema2 仍记录 resourceVersion、stageRoot、officialApk 的 manifest/size/sha256 和完整 files 列表。files 覆盖新底包 manifest 及其所有输入、原 frozen 文件与暂存清单，除 inventory 自身外不遗漏。原 schema1 与分段工具可作为历史兼容保留，当前默认固定到新 inventory SHA。

所有原 APK 内容和 bundle 关闭 Git 换行转换与过滤；只有明确锚定的仓库说明、新 manifest 与根 inventory 等自有文本启用 LF。

## 准备入口与失败处理

新增 `tools.apk_directory` 负责独立导出、校验、还原。`tools.prepare_resources` 先核对根 inventory 固定 SHA 和完整文件集合，再生成同名缓存底包及43份参考；已验证缓存可复用，输入损坏时不能被缓存掩盖。

路径必须是规范相对路径，无绝对路径、上跳、驱动器、重名或大小写别名，拒绝 symlink/junction 重定向和输入输出覆盖。数值拒绝 bool/负数/溢出；元数据、文件数和输出有界。逐个逻辑内容与压缩载荷散列核对，流式拼接真实 bundle，完整底包校验后原子替换。失败保留旧有效输出。

主仓库 `.gitmodules` 请求 shallow，手册明确 `--depth 1` 固定子模块；Git历史仍可追溯。上传按有界提交分批推送，最终资源可匿名读取后才更新主仓库 gitlink。

## 验收

小型独立 ZIP 夹具和异常测试先红后绿。真实 Windows 与 WSL/Linux 各从新目录重建完整底包并核对 SHA；真实目录与已提交 Git blob 一致。没有旧兄弟项目或旧缓存的隔离克隆按手册准备，跑完整回归，实际构建、对齐、签名并验 byte128。

MuMu 用隔离测试实例验证新包首次断网准备、原主页／成员／详情与公共导航、断网冷启和存档持久化；保护原实例、官方 App 和现有账号。分别记录宿主、跨平台和设备证据。随后按功能 PR→test→main 发布并恢复进度网页。
