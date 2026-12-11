# 本次归档验证

日期：2026-12-11。范围：公开成果归档，不操作游戏设备，不执行旧客户端接入或重新验收旧游戏系统。

未完成的旧竞技候选与世界 BOSS 半成品保持为未应用补丁。本次没有修改旧工作树、操作游戏设备，或声称这些候选已验收。

## 文件与公开范围

- `SNAPSHOT.json` 中 260 项来源文件的字节数与 SHA-256 全部逐项一致。归档目录共 263 个 UTF-8 文本文件，约 3 MB；其中 254 项来自旧已提交基线，其他项为候选、半成品及接手记录。
- 高置信凭据/私钥模式扫描未发现匹配；禁止提交的游戏包、资源二进制、个人数据、数据库、私钥及压缩档扩展名没有进入归档。
- 对照本地真实归档中的原玩家与卡牌标识，再次扫描公开目录，残留匹配为 0。原始值和替换映射不上传；合成 int64 边界样例保留。
- 导出前后 12 个世界 BOSS 源文件的 SHA-256 一致。竞技候选工作树保持原提交和干净状态。

## 补丁与语法

在本分支根目录执行：

```bash
git apply --check --directory=archive/in-client-offline/source archive/in-client-offline/candidates/arena-native-lifecycle.patch
git apply --check --directory=archive/in-client-offline/source archive/in-client-offline/wip/world-boss.patch
```

两条命令均退出 0。它们分别对公开基线检查，未应用，也未宣称两个相交补丁可以直接叠加。

- Python `ast.parse` 检查 72 个归档 Python 文件，全部通过。
- Lua 5.4.8 `luac54 -p` 检查 92 个归档 Lua 文件，全部通过。普通沙箱首试遇到已知 `WinError 623`，同命令、同目录受控重跑后为 0 失败；没有将环境错误当成业务失败。

## 当前独立服务端回归

在本归档分支根目录执行：

```bash
python -W error tools/check.py
```

实际输出 `Ran 59 tests in 3.918s`、`OK`，退出 0。该套件验证本分支所基于 `main` 的独立服务端底座、协议、事务、停止恢复与进度生成。归档不进入它的测试发现或打包路径，因此这些结果不能代替旧离线游戏系统的测试。

## 保留的旧失败与未验收项

2026-12-10 主工作树检查曾得到 426 通过、3 失败、0 跳过：伴侣元数据 LF/CRLF 字节差异、世界 BOSS runner 参数错位、RPC 统计期待值差异。该检查的原记录保留在 `evidence/takeover-VERIFICATION.md`。本次不修这些问题，也不将旧竞技候选报告的 429 项结果套用于包含世界 BOSS 半成品的主工作树。

本次没有重新运行依赖本地原资源、个人夹具与私钥的完整旧套件，没有构建或安装旧伴侣 APK，也没有新增原 UI、冷启动或完整游戏验收结果。
