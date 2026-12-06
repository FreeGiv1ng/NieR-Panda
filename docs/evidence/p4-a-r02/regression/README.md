# R02 六组 F6 回放与 P3 回归

Windows x64、Godot 4.7.2 Stable、60 Hz 物理。R02 实际输出的 26 份轨迹均与 R01 固定提交 `c3f1d91c4f5080b364cd35caffe518eeba8dfe8b` 的相应文件逐字节相同。又直接从 P4-A 主体固定树提取对应的 26 份文件，从 P3 已验收固定树提取其中 24 份 P3 文件，全部逐字节相同。每份 gzip 均已解压校验 CRC，再比较完整原始字节，包括事件先后、身份、时间、全部字段与换行。[每份路径、提交、行数、字节数及两侧 SHA-256](trace-comparison.json)

## 六组真实玩家输入

模拟 30/144 Hz 显示的两个独立进程各执行 3,793 物理步、40 项断言。显示帧分别为 1,897 和 9,104。六个组均到达任务成功，依次用 500、610、391、680、395、1,097 步，结束生命分别为 1、2、5、5、4、2。两档各记录 242 次射击付费、27 次擦弹、1 次闪避及 1 次净化。[30 档实际结果](p4-dual/30/results.json) · [144 档实际结果](p4-dual/144/results.json)

两份完整逻辑轨迹各 10,626 行、24,381,807 字节，SHA-256 均为 `ad1c1dc342e9a8b2d367683f73e5b4469bfc68b1e2708905d0d52eac95b41aaa`。[双率核对](p4-dual/comparison.json) · [30 档完整轨迹](p4-dual/30/trace.jsonl.gz) · [144 档完整轨迹](p4-dual/144/trace.jsonl.gz)

## P3 受影响的运行链

| 检查对象 | 实际结果与证据 |
| --- | --- |
| A～C、既有观察场景 | 最终完整运行 12 个 headless、13 个 Vulkan 进程，全部退出 0。含实际运动、枪弹及几何，同一模拟显示率有独立的运动与战斗轨迹。[逐项结果](abc/checks.json) · [运动](abc/motion/comparison.json) |
| C-Final 和 D | 有限高度几何 226 项断言。D 双率各 502 步、69 项断言，另含脉冲、接触、输入边界、两档连续闪避曲线。[有限高度](d/c-final/comparison.json) · [D 结果](d/comparison.json) |
| E | 103 个场景，双率各 13,823 步、278 项断言。另跑网格、DEC-117 时序，并从轨迹复核任务结果。[两档结果](e/comparison.json) · [独立核算](e-audit.json) |
| F | 主链两档各 4,713 步、139 项，边界各 6,355 步、95 项，高速检查点各 2,624 步、36 项。[主链](f-chain/comparison.json) · [边界](f-edges/comparison.json) · [高速检查点](f-dash-independent/comparison.json) |
| G | 两档各 3,208 步、55 项。独立复算 5,041 条资源流水。CP-02 第 7 代第 53 笔从 78.60000000000032 到 100，实际增加 21.39999999999968。[两档结果](g-chain/comparison.json) · [流水复算](g-chain/audit.json) |
| CP-03 | 确认、取消、跳过和新进程读回共六进程、141 项断言，4 次实际受控阻断改名。三个交互进程各有 2,772 行轨迹，三个读回进程均为 0 个物理步，实际磁盘指纹在进程间一致。[进程及指纹明细](cp03/processes.json) |

P3 既有 18 份双率轨迹共 71,492 行，六份 CP-03 轨迹另计 8,316 行。这些存档回归按既有驱动执行，CP-01 及 CP-03 两类历史偶发发布失败仍按 R01 的限定结论登记。

## 执行副本与一次工具输入补齐

隔离工程从 R01 固定树提取原有 508 项输入的 Git 对象并干净导入。回归开始时叠加本批唯一修改的生产脚本 `scripts/combat/combat_world.gd`（Git blob `1078535d31119664414dc2c123db87c623d7eb1c`），以及 R02 专项脚本和 UID。本页各进程不加载 R02 专项，该脚本在本次副本中的 blob 为 `6eb80b518cba3c869c9fc76fe9e3f50ed78f373f`。回归清单保留这次具体的 510 个输入；A～C 和 D 的二次 checkout-index 副本逐文件 SHA-256 也与该清单一致。专项最终版本及其针对性执行见本批总表。[实际 510 项输入](run-inputs.json) · [R02 复核入口](../README.md)

首次 A～C 的 E5 布局进程结束后，Python 读取固定布局参考文件时报告 FileNotFoundError，套件停止。两份比对用报告位于 docs 目录。将 R01 固定树中的 layout.json 和 viewer.json 加入隔离副本后，重新执行完整 A～C。E5 的两项输出均匹配历史参考文件。首次停止前的观测与完整失败日志均保留，日志中的本机绝对路径已隐去。[首次检查记录](first-abc-checks.json) · [首次错误](first-abc.log) · [各进程退出码与两份参考对象](exits.json)

六组与 F、G 使用固定工程的 tools/p3_f/run_chain.py 分别加载对应回放脚本。A～E 使用 tools/p3_f/regression.py，CP-03 使用 tools/p3_final/cp03_trials.py 的默认入口。每个驱动创建隔离输出、用户目录和测试槽，按需干净导入。具体参数可参照 R01 的[复现说明](../../p4-a-final/regression/README.md)。
