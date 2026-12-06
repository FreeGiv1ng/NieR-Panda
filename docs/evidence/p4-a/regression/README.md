# P4-A 对 P3 正式系统的回归

本批在 Windows x64 使用 Godot 4.7.2 Stable 的实际进程。干净副本以 P3 接受提交 `220674ba51c773b30781164c752be778a74ea6dd` 为底，只叠加本批公开工程输入。来源清单给出 504 个 Git blob 及 SHA-256，含保持 P2 原 blob 的全部 56 个资产文件。各进程使用测试专用目录，真实存档未参与测试。[最终副本清单](inputs.json) · [导入器生成项](generated.json) · [干净导入输出](clean-import.log)

## 本次技术自测

| 对象 | 实际结果 | 原始入口 |
|---|---|---|
| A/B/C 正式入口、运动、战斗与历史查看器 | 25 个进程，12 个 headless、13 个 Vulkan；全部退出 0。覆盖实弹、连续运动、墙体及旧查看器。 | [逐进程结果](abc/checks.json) |
| C-Final 有限高度、DEC-115 | 23 例，226 项断言，失败 0；保留各部位解析接触时间、几何见证点和实测命中。 | [独立几何对照](d/c-final/comparison.json) |
| D 统一资源、闪避、脉冲、接触与 DEC-116 | 30/144 两档各 502 步、69 项断言。另跑连续接触、显示、输入边界与两率闪避曲线。 | [双率及补测](d/comparison.json) |
| E 感染、任务与守护 | 两档各 103 个场景、13,823 步、278 项断言。含 DEC-117 时序，保留原来的 D05 A/B 试件。 | [双率](e/comparison.json) · [独立复算](e-audit.json) |
| F 主链、边界及恢复 | 每档主链 4,713 步、139 断言，边界 6,355 步、95 断言。另跑 38 项快照语义、8 项 UI、三处修复及容量奖励。 | [主链](f-chain/comparison.json) · [边界](f-edges/comparison.json) · [快照语义](schema_checks.log) · [UI](ui-checks.json) · [奖励](reward_checks.log) |
| F 高速经过 CP-03 / 主动选择 | 两次套件执行在 CP-01 首次发布处停止，详见下节。独立启动同一最终公开工程后，两档各 2,624 步、36 项断言通过。 | [最终独立双率](f-dash-independent/comparison.json) |
| F 存储与教学 | 单槽验证 57 个实际进程、35 项断言，含受控中断。教学三个新进程依次验证未完成教学、重新教学、继续进度。 | [单槽事务和日志清单](f-store/transactions.json) · [教学重启](f-restart/) |
| G 综合链 | 两档各 3,208 步、55 项断言，轨迹 SHA-256 均为 `9516fb9d8e0ebc53c84d90d5c643e82cab4dc606d2e92d267451e0971bea94a8`。独立复算 5,041 条资源流水。CP-02 第 7 代第 53 笔从 78.60000000000032 变为 100，实际 +21.39999999999968。 | [双率](g-chain/comparison.json) · [流水明细核算](g-chain/audit.json) |
| 最终收束 CP-03 六进程 | 确认重试、取消、跳过及各自新进程读回共 141 项断言。以 Win32 句柄四次实际阻止候选目录改名；确认分支两次失败保护旧 CP-02 和当局状态，最终同窗口成功。 | [六个进程与实际磁盘指纹](cp03/processes.json) · [确认分支](cp03/confirm/results.json) · [独立比对](cp03/baseline.json) |

## CP-01 首次目录发布失败

两次均出现在 F-dash 30 档第 28 步、第 14 个显示帧。第 3 项断言为 CP-01 提交成功，实际返回 `publish_candidate`、Godot error 1。预期代次 1，源目录存在、目标尚不存在；失败前后都是第 0 代空槽，候选记录与目录清理均返回 0。两次流程按测试工具的停止约定退出 1，没有执行到同次运行的 CP-03。两份失败轨迹解压后的 SHA-256 均为 `717f31a3320fc3aff96b6f8dfeef386e8c1147cb298de6b073041b18c30a209f`。[较早副本的失败](earlier-public/f-dash/30/results.json) · [较早副本来源](earlier-public/inputs.json) · [最终副本的失败](f-dash/30/results.json) · [引擎诊断](f-dash/30/engine.log)

第三次使用同一最终副本和同一 checkpoint_dash.gd，从仓库根的 run_chain.py 单独启动。这使测试专用 scratch 位于另一目录。30 和 144 档均合法完成，分别有 1,312 和 6,296 个显示帧，未注入故障。两份完整轨迹逐字节等于 P3-final。在该次与前两次之间未修改存储发布逻辑。独立运行成功无法确定先前目录改名失败的根因。P3 历史偶发 CP-03 与本批两次 CP-01 分属不同实测记录，保留未归因状态。当前证据支持失败保护、取消/重试和成功后的恢复路径，尚不能保证 Windows 上每次发布都成功。

## 固定提交的逐字节对照

从上述固定提交用 `git show` 直接读取历史路径。对 gzip 完整解压并验证 CRC，以解压后的原始字节比较。未压缩 CSV/JSONL 直接比较，全文件保留原始换行、字段与序号。运动、C 战斗、D 战斗与曲线、E 任务、F 三组和 G 一组，各有 30/144 两份，总计 18 份、71,492 行。18 份均与固定基线一致，其中 F/G 四组共 33,932 行。[每份历史路径、当前路径及两侧哈希](fixed-base.json)

另将 CP-03 六进程的六份轨迹按同一方法与 P3-final 比较。三个交互进程各 2,772 行，三个重启读回进程为 0 个物理步，另有各自的状态断言和磁盘指纹。六份轨迹均与基线一致。[六项对照](cp03/baseline.json)

## 复现

先按 P3-final 使用公开输入清单准备已导入的干净副本；设置 `$project`、`$godot`（主可执行文件）和新的隔离输出目录 `$out`。A～E 的历史驱动为 tools/p3_f/regression.py，F 的套件为 tools/p3_g/recovery_regression.py。输出目录和单槽均须使用新的路径以保留对照。

```powershell
python tools/p3_f/run_chain.py --project $project --godot $godot --script res://tools/p3_g/integration.gd --out "$out/g-chain"
python tools/p3_g/audit_integration.py "$out/g-chain" --out "$out/g-chain/audit.json"
python tools/p3_final/cp03_trials.py --project $project --godot $godot --out "$out/cp03"
python tools/p3_f/run_chain.py --project $project --godot $godot --script res://tools/p3_f/checkpoint_dash.gd --out "$out/f-dash-independent"
python tools/p3_f/store_trials.py --project $project --godot $godot --out "$out/f-store"
python "$project/tools/p3_f/run_restart.py" --godot $godot --out "$out/f-restart"
```

本页记录 P4-A 期间的工程回归。P3 的用户七项试玩、当时的 GPU 压力、原生输入与已接受的其他限定结论按原档引用，本批实测 GPU 数据另见 P4-A 试件记录。
