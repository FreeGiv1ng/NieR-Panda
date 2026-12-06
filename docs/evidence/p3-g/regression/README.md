# P3-G 公开源与 A～F 回归

从固定 F 提交 `8f546ecd8a034a93d7516a993cc42b97fce2218a` 创建本地独立 Git 副本。对本批明确列入的运行文件建立索引，再逐件将原始 Git 对象字节写入副本，比对文件 SHA-256 以及 Git blob ID。沿用公共 project.godot。每份清单内的 56 个 assets 文件相对受审 P2 阶段路径和 blob 均相同。干净导入只在最终副本生成九个历史查看器脚本 UID。[最终 473 项输入](fixed-inputs/inputs.json) · [引擎生成的 UID](fixed-inputs/generated.json) · [清单差异](manifest-delta.json)

| 执行副本 | 实际用途和差异 |
|---|---|
| [prepare-01](prepare-01/inputs.json) | 开工过程中准备的中间副本。生成的 G 文件 UID 随后回填到交付清单。 |
| [final](final/inputs.json) | 冻结 473 项输入，从独立 Git 索引完成 A/B/C、D/C-Final 和 E 回归。 |
| [delivery](delivery/inputs.json) | 同样 473 项。与上一份仅 CORE 几何试件的原精度坐标输出代码不同；重新执行 A～E 以及 F 的整套适用检查。 |
| [fixed-inputs](fixed-inputs/inputs.json) | 相对 delivery 只有 G 的 `tools/p3_g/playable.gd` 一项测试调整，使用实际模型网格验证 G5 双半径选项。A～F 及正式运行文件字节相同。最终 G 试件使用这份独立导入。 |

## 实际复跑

| 检查 | 观察结果 | 原始证据 |
|---|---|---|
| A/B/C 与历史查看器 | 25 个 Godot 进程正常退出。覆盖正式入口与视口 Vulkan、A 逻辑、B 移动、C 弹丸和有限高度几何、历史 P2 查看器及独立性。 | [25 项进程](delivery/abc/checks.json) · [输入与运动双率](delivery/abc/motion/comparison.json) |
| D 与 C-Final | 30/144 每档 502 步及 69 项断言，另测闪避曲线、擦弹、边沿输入、脉冲、固定高度旋转部位。 | [D 回放与专项](delivery/d/comparison.json) · [C-Final 有限高度](delivery/d/c-final/comparison.json) |
| E | 每档 103 场景、13,823 步、278 项断言。网格及统一时刻检查、D04/D05 独立再算、供能实际入账 76.44890068 均成立。 | [完整轨迹](delivery/e/comparison.json) · [独立再算](delivery/e-audit.json) · [网格](delivery/grid_checks.log) · [时序](delivery/timeline_trials.log) |
| F 实际跨房链 | 每率 4,713 步、139 断言；含先领后存、先存后领、玩家与节点失败、主动重试、终局写入失败与重写、十二轮回收。 | [主链](delivery/f-chain/comparison.json) |
| F 额外状态及高速经过 | 每率 6,355 步、95 断言，双跳、低血、部分感染、终态、旧档损坏保护。CP-03 高速经过专项每率 2,624 步、36 断言，E 明确选择后放行。 | [边界与低血链](delivery/f-edges/comparison.json) · [高速 CP-03](delivery/f-dash/comparison.json) |
| F 存档和重启 | 单槽专项实际 57 个 Godot 进程、35 项断言；应用级损坏、两处真实进程终止、旧指纹竞争和文件锁测试。教学在三个独立进程重启。跟踪硬件断电与交付环境。 | [事务及指纹](delivery/f-store/transactions.json) · [教学重新启动](delivery/f-restart.log) |
| F 领取、语义和界面 | 逐件真实 H/F 及同刻伤害检查，模式与逻辑身份验证，8 个界面操作分支正常。 | [领取](delivery/reward_checks.log) · [语义](delivery/schema_checks.log) · [界面](delivery/ui-checks.json) |

对 F 的 Git 历史原始证据独立解压并按 LF 比较。B 运动 2,748 行、C 战斗 1,093 行、D 闪避 607 行、D 全链 502 行、E 全链 13,830 行、F 主链 4,731 行、F 边界 6,373 行、F 高速 CP-03 2,629 行均全文件相等。两档内部精确轨迹及确切哈希见各自比较记录和[历史对照](delivery/history.json)。

## 复现

在固定 G 提交检出后，给出新的副本和输出目录。两条命令使用同一组路径。Windows 引擎传普通可执行文件以便存储故障测试终止实际写入进程。复现需可创建目录、正常本机 Git 和原生 Vulkan 图形窗口。测试运行使用隔离档案与临时目录。

```powershell
python tools/p3_f/regression.py --prepare --ref HEAD --godot $env:GODOT --project build/g-public-repeat --out build/g-regression-repeat --suite d e abc
python tools/p3_g/recovery_regression.py --godot $env:GODOT --project build/g-public-repeat --out build/g-regression-repeat
```
