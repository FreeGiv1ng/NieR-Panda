# P3-F 公开输入和前序回归

本批从 P3-E 固定提交准备本地独立 Git 副本，对明确列举的运行文件建立隔离索引。将索引内的 Git blob 字节直接写入执行目录，逐件比对 Git 对象 ID 和 SHA-256。私有工作树的 project.godot 未进入副本。引擎使用独立用户目录。所比较的 56 个 P2 资产相对 P2 受验提交无变更。

| 套件 | 覆盖 | 原始结果 |
|---|---|---|
| A/B/C、历史 P2 入口 | 25 个 Godot 进程，含两个 Vulkan 正式入口／视口检查、历史查看器，30/144 会话、玩家轨迹与弹丸接触 | [运行清单](final/abc/checks.json) · [运动轨迹](final/abc/motion/comparison.json) |
| D 与 C-Final | 每档 502 步、69 项断言，另含能力输入、擦弹、脉冲、闪避曲线和 C-Final 23 条几何路径、226 项断言 | [D](final/d/comparison.json) · [C-Final](final/d/c-final/comparison.json) |
| E | 每档 13,823 步、103 个情景、278 项断言；两档 13,830 行轨迹一致。方格专项 62 项、时序专项 21 项，Python 再算局部供能和 D04／D05 对照 | [双率](final/e/comparison.json) · [独立再算](final/e-audit.json) · [方格](final/grid_checks.log) · [时序](final/timeline_trials.log) |
| 历史差异 | B 运动、C 战斗、D 闪避、D 会话和 E 完整轨迹与 P3-E 固定提交的对应证据逐字节相同 | [文件行数与 SHA-256](history.json) |

[首次公开输入](prepare-03/inputs.json) 与[首轮回归](first/)保留了工程实施期间的检查。验收版另存[运行源清单](final/inputs.json)。[试玩调整后的清单](delivery/inputs.json) 增加 CP-03 高速专项及其 UID，更新试玩器的操作说明和节点失败试件参数。两份输入的逐路径差异见历史比较。

归档前加严任务终态校验和提交前指纹复核后，以[冻结的 447 项输入](locked/inputs.json)重新执行整套。[A/B/C 和 P2](locked/abc/checks.json)、[D 和 C-Final](locked/d/comparison.json)、[E 双率](locked/e/comparison.json)和[独立再算](locked/e-audit.json)均留有原始输出。五项历史完整轨迹仍与 P3-E 逐字节一致。同期[单槽 57 进程](../store/locked/transactions.json)通过 35 项断言。

第一次准备公开副本时，本地 Git 在 Windows 沙箱中创建 MSYS 命名对象失败，未进入测试。获准在隔离副本运行后，输入审计发现 `combat_world.gd` 工作树 CRLF 与索引 LF 字节不同。准备器改为逐件导出 Git 原始 blob 并核对哈希，随后干净导入成功。历史 P2 查看器缺失的九个 UID 仅由引擎在副本中生成，清单单列。本批新脚本的 UID 在交付清单中提供。

## 重跑

在对应固定提交的工作树运行。公开项目路径和输出目录须为新路径。设置 `GODOT` 为本机 Windows Godot 可执行文件。下列命令准备公开输入并重跑全套。

```powershell
python tools/p3_f/regression.py --prepare --ref HEAD --project build/recheck-public --out build/recheck-regression --godot $env:GODOT --suite d e abc
```
