# P3-E 前序回归

验收使用 Windows x64 Godot 4.7.2 Stable。两套执行器从公开 Git 暂存区导出工程，使用独立导入缓存及用户目录。运行所用源文件哈希分别见综合检查的 `source-sha256.json` 和能力回放的 `sources.json`。

## 最终公开源回归

| 检查 | 实测结果 | 原始记录 |
|---|---|---|
| A/B/C 与 P2 受影响入口 | 25/25 个进程，封装脚本退出 0；两档 A 逻辑、C 战斗完整轨迹相同 | [检查清单与参数](abc-final/checks.json) |
| B 真实运动 | 每档 2,747 步、197 项断言；两档及历史完整 CSV 相同 | [双率](abc-final/motion/comparison.json) |
| D 真实能力会话 | 每档 502 步、69 项断言；30/144 两档完整输出相同；擦弹、输入边沿、脉冲表现与闪避专项通过 | [执行器及散列](d-final/comparison.json) |
| C-Final | 23 个有限高度路径，226 项断言，独立几何预期全部相符 | [几何专项](d-final/c-final/comparison.json) |
| 历史对照 | D 会话九个新增观察事件之外，502 条记录全字段相同。完整 B 移动、C 战斗、D 闪避文件 SHA 与历史相同 | [完整散列与行数](baseline-final.json) |
| 工程及资产 | 两次独立导出各 411 个源路径，逐路径哈希一致。综合检查运行前后变更 0 个；相对 P2 基线的资产路径和 blob 无差异 | [综合源清单](abc-final/source-sha256.json) · [D 源清单](d-final/sources.json) |

## 首轮记录

- [综合检查](abc-attempt01/checks.json) 中 25 个 Godot 进程均退出 0，无引擎错误。包含 12 个 P2 检查、两个 P2-F 场景、Vulkan 正式入口和视口，另运行 P3-B 双率运动检查。封装脚本在最后一步返回 1。它在运行前导出初始暂存树，收尾时重新枚举索引，此时新增的 `guard_camera.gd` 尚未包含在该临时目录。保存了[异常](abc-attempt01/runner.txt)及全部原始输出。
- [P3-D 首轮干净回放](d-attempt01/comparison.json) 通过，每档 502 个物理步、69 项断言，实际模拟显示帧数 251/1203。包含真实擦弹接触、脉冲表现、输入边沿、两档闪避曲线、C-Final 有限高度几何。
- 两档 D 会话轨迹相对已验 D 基线各增加 7 条 `infection_pulse` 和 2 条 `mission_terminal`。逐条保留其余事件次序并比较每条记录的所有字段，502 行全部相符。B 移动、C 战斗及 D 闪避的三份完整轨迹文件与前序基线逐字节一致。[首轮散列、逐行结果](baseline-attempt01.json)

## 复现

在仓库根运行，输出目录须为新目录。设置环境变量 `GODOT` 为本机控制台版本引擎的绝对路径。

```powershell
python tools/p3_a/verify.py --godot $env:GODOT --combat --out docs/evidence/p3-e/regression/abc-repeat
python tools/p3_d/replay.py --godot $env:GODOT --out docs/evidence/p3-e/regression/d-repeat
python docs/evidence/p3-e/regression/compare_baseline.py abc-repeat d-repeat
```
