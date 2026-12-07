# P4-B 在公开输入副本上的历史回归

Windows x64 Godot 4.7.2 Stable 在本批最终的 539 项公开运行输入上执行了 21 个专项或运行器，全部退出 0。下列统计来自本次输出。对照版本为 R02 固定提交 `41ab4118af5e80c837e0f5906f5ff92fb73fff41`。[本次退出码](runs/exits.json) · [原始结果文件目录、散列及通过数](runs.json)

## P4-A 主体及两轮修订

五个专项的 996 项断言逐项读取实际通过标志，全部为真。下表原始文件采用无损 gzip 封装，可还原运行器写出的全部字节。[逐文件字节对照及全部差异的 JSON 路径](checks.json)

| 专项 | 通过／执行 | 本次输出与 R02 对照 |
| --- | ---: | --- |
| 八种敌人 | 279/279 | 断言和独立事件文件分别逐字节相同。[断言](checks/actors/checks.json.gz) · [事件](checks/actors/events.jsonl.gz) |
| 部署、复制与保护 | 106/106 | 结果和独立事件文件分别逐字节相同。[断言](checks/deployment/deployment-results.json.gz) · [事件](checks/deployment/deployment-events.jsonl.gz) |
| 边界 | 101/101 | 含事件的原始结果逐字节相同。[结果](checks/boundaries/checks.json.gz) |
| R01 | 196/196 | 含 40 个观测场景及 415 条事件的原始结果逐字节相同。[结果](checks/r01/checks.json.gz) |
| R02 | 314/314 | 42 个场景，628 条战斗事件。42 组初态、全部断言、战斗事件、观测结果都与固定版相同。46 条资源回执的进程局部身份不同。[完整结果](checks/r02/checks.json.gz) |

R02 的 46 处差异全部位于 `/resource_events/i/1/session_id`（i＝0～45）。受审 JSON 的对象号为 46741325251，本次为 47093646789。GameSession 建立账户时传入当前实例的 `get_instance_id()`。同一进程的这些回执均指向同一实例，代次、序号、逻辑时间、资格、金额、余额及其他字段逐项相同。归档保留两侧的实际字段值和原始散列。[账户建立位置](../../../../scripts/core/game_session.gd) · [R02 固定观测](../../p4-a-r02/boundaries/verified.json)

## 26 份完整稳定轨迹

从 R02 固定 Git 对象读取每个 gzip，完整解压以校验 CRC，再和本次相应的完整原始字节比较，包括字段、身份、时刻、顺序及换行。26 份全部相等，累计 101,060 行、119,979,526 字节。另对本目录归档的每份 gzip 回读复核。清单逐件列出本次输出路径、归档路径、受审 blob、两侧原始 SHA-256、行数、字节数、CRC32 和归档文件 SHA-256。[完整逐件对照](traces.json)

| 对象 | 每档轨迹行数 | 本次运行的断言或观察 |
| --- | ---: | --- |
| P4-A F6 六组，30/144 | 10,626 | 每档 3,793 步、40 项，六组复用各自历史配置。[双率摘要](runs/p4-dual/comparison.json) |
| P3-B 运动，30/144 | 2,748 | 每档 2,747 步、197 项，CSV 计入表头。[结果](runs/motion-30/results.json) |
| P3-C 战斗，30/144 | 1,093 | 每档 528 步、124 项。[结果](runs/combat-30/results.json) |
| P3-D 资源与连续闪避，30/144 | 分别 502、607 | 每档资源 69 项，闪避 26 个场景、153 项。[资源双率](runs/d/comparison.json) · [闪避](runs/dash-30/results.json) |
| P3-E 感染与任务，30/144 | 13,830 | 每档 13,823 步、278 项。[双率结果](runs/e/comparison.json) |
| P3-F 主链、边界、闪避过检查点，30/144 | 分别 4,731、6,373、2,629 | 每档分别 4,713、6,355、2,624 步，139、95、36 项。[主链](runs/f-chain/comparison.json) · [边界](runs/f-edges/comparison.json) · [闪避](runs/f-dash-independent/comparison.json) |
| P3-G 综合链，30/144 | 3,233 | 每档 3,208 步、55 项。[双率结果](runs/g-chain/comparison.json) |
| CP-03 六进程 | 三份各 2,772，三份 0 | 确认、取消、跳过各对应一次新进程读回。三份零行轨迹均为读回时的实际空输出，对应断言和槽位指纹另存。[进程结果](runs/cp03/processes.json) |

P3-C-Final 另执行有限高度几何专项，23 个场景、23 个对应的结算样本，226 项断言通过，已将实际几何 oracle 与结算结果归档。[场景](runs/finite/cases.json) · [结算](runs/finite/settlements.json) · [逐场比较](runs/finite/comparison.json)

## 检查点发布与新进程读回

CP-01 复验两个进程，第 28 步主动确认时受控阻断一次实际改名。失败停在原确认窗口，空槽保持。合法重试成功，新进程读回同一记录，两个进程的 10＋2 项断言通过，检查点文件的 SHA-256 均为 `15f6d54bbfe26445a55a9b3b672dd84c22d3a525bf656aea3f09890ded396a58`。本次 CP-01 的两份轨迹单独收录。[确认记录](runs/cp01/confirm/results.json) · [确认轨迹](runs/cp01/confirm/trace.jsonl.gz) · [读回轨迹](runs/cp01/restart-confirm/trace.jsonl.gz) · [进程及磁盘散列](runs/cp01/processes.json)

CP-03 确认、取消、跳过与各自读回共 141 项通过，六进程的受控发布阻断共 4 次。各读回进程取得其对应的实际槽位记录。历史两次非注入 CP-01 发布失败与偶发 CP-03 发布失败继续保留未归因状态。本批正式四房在正式入口上的恢复验证另列。[CP-03 指纹](runs/cp03/processes.json) · [P4-B 教学、CP-01 与恢复](../profile/README.md)
