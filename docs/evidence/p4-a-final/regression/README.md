# R01 六组回放及 P3 回归

2026-12-06 使用 Windows x64 Godot 4.7.2 Stable，在隔离副本实际运行 26 份轨迹。六组试件的 30/144 两档均通过，完整字节与 P4-A 原受审提交相同。P3 的 18 份双率轨迹及 CP-03 的 6 份进程轨迹也分别等于 P4-A 受审提交和 P3 最终提交。[逐份归档、字节数、行数、双侧 SHA-256 及固定历史路径](trace-comparison.json)

## 六组玩家输入

按 60 Hz 推进物理，30/144 两档分别产生 1,897 / 9,104 个显示帧。每档 3,793 物理步、40 项断言，六组全部完成。第 1～6 组结束生命依次为 1、2、5、5、4、2；实际通过时间、必要目标名单、生命、能量及操作计数均保留在各档结果中。每档完整轨迹 10,626 行、24,381,807 字节，SHA-256 均为 `ad1c1dc342e9a8b2d367683f73e5b4469bfc68b1e2708905d0d52eac95b41aaa`。[双率比较](p4-dual/comparison.json) · [30 档结果](p4-dual/30/results.json) · [144 档结果](p4-dual/144/results.json) · [30 档轨迹](p4-dual/30/trace.jsonl.gz) · [144 档轨迹](p4-dual/144/trace.jsonl.gz)

## P3 受影响范围

| 对象 | 本轮观察 | 证据 |
| --- | --- | --- |
| A～C、旧查看器 | 12 个 headless、13 个 Vulkan 进程全部退出 0；B 连续运动和 C 战斗双率逐字节相等。 | [逐进程检查](abc/checks.json) · [运动两档](abc/motion/comparison.json) |
| C-Final、D | 有限高度几何 23 例、226 断言通过。D 两档各 502 步、69 断言，另验弹丸接触、脉冲、输入边界、连续闪避曲线。 | [有限高度量测](d/c-final/comparison.json) · [D 检查](d/comparison.json) |
| E | 两档各 103 个场景、13,823 步、278 断言通过。感染网格、任务、守护、DEC-117 时间线另以轨迹独立核算。 | [双率](e/comparison.json) · [独立核算](e-audit.json) · [网格](grid_checks.log) · [时间线](timeline_trials.log) |
| F | 两档各完成主链 4,713 步、139 项；边界 6,355 步、95 项；独立高速路线 2,624 步、36 项。 | [主链](f-chain/comparison.json) · [边界](f-edges/comparison.json) · [CP 高速路线](f-dash-independent/comparison.json) |
| G | 两档各 3,208 步、55 断言通过。独立核算 5,041 条资源流水，包括 CP-02 第 7 代第 53 笔从 78.60000000000032 到 100，实际增加 21.39999999999968。 | [两档](g-chain/comparison.json) · [流水核算](g-chain/audit.json) |
| CP-03 | 确认、取消、跳过及三个独立新进程读回共 141 断言，真实阻断目录发布 4 次；三个交互轨迹各 2,772 行。三个重启进程均为 0 物理步，含磁盘指纹与状态断言。 | [实际进程、断言和指纹](cp03/processes.json) · [确认后重启](cp03/restart-confirm/results.json) |

首次并行启动 CP-03 时，隔离工程还没有 `build` 父目录。Python 准备临时目录返回 WinError 3，尚未创建 Godot 进程。父目录就绪后单独启动同一驱动，六个进程全部完成。该项退出状态与其余回归退出码分开记录。终版主机驱动已补建临时目录的父目录。[首次启动日志（本机路径隐去）](cp03-prelaunch.log) · [两次启动状态及 P4 结果](attempt-01.json)

## 输入和原始差异核对

隔离副本从 `0609d4b4318f0e7d40d15346d1ea135070adcd2c` 的 504 个公开输入及正式 project.godot 导入，按 Git blob 加入本轮四份生产脚本、CP 运行器及两个测试脚本和 UID。逐项核对 508 个输入的 SHA-256。56 个 P2 冻结资产与 `179aabf07e2377d2dc8e31219a9c37fba470a415` 对应 Git blob 一致。各进程使用隔离目录及新建的测试槽。[本次实际运行输入](run-inputs.json)

六组与 P3 回放期间，未加载的 R01 新增专项随后补充了断言。清单记录其运行副本 blob `ff8080c71be6b404dc663835f5a341afde2c1e3a`，最终专项 blob 为 `cb66d734e8f63e1e410350d7e98b060843e948a8`。上述 CP-03 六进程以 `68f6ea422ee19ee2de7bd517aa4813e768cfdbe3` 版 Python 驱动执行；补建目录后的版本为 `49866a733b59f7f8c8853e629bfa9666f7d357ed`。四份生产脚本的运行版本列在清单中。[R01 专项材料](../boundaries/) · [CP-01 专项诊断](../cp01/README.md)

26 份实际输出全部归档为 gzip。每份解压验证 CRC，从 Git 固定树直接提取对应历史文件，逐字节比较解压后的完整数据，保留换行、事件次序和全部字段。P3 双率的 18 份共 71,492 行，CP-03 六份另计 8,316 行。全部与对应历史字节相同。新增针对免伤与抵消的观察见 R01 专项。

复现时先按本页清单准备公开副本并导入，为临时目录及 APPDATA 分配独立可写位置。六组、F 三组、G 均使用 tools/p3_f/run_chain.py，分别指定 res://tools/p4_a/replay.gd、res://tools/p3_f/{chain_checks,flow_edges,checkpoint_dash}.gd、res://tools/p3_g/integration.gd；G 另用 tools/p3_g/audit_integration.py 读取两份完整轨迹。A～E 使用 tools/p3_f/regression.py 的 `--suite d e abc`；CP-03 运行 tools/p3_final/cp03_trials.py，保留各自的输出和干净槽。[上一批复现命令](../../p4-a/regression/README.md#复现)
