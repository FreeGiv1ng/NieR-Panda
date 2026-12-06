# CP-01 首次发布补充诊断

2026-12-06，Windows、Godot 4.7.2，受审提交 `0609d4b4318f0e7d40d15346d1ea135070adcd2c`。原批量入口与独立入口各跑一次双率，两种入口都成功。另在真实 CP-01 确认窗口受控阻断一次目录改名，随后从原窗口成功重试，用新进程恢复同一份记录。两次历史非注入错误仍未归因。

## 两种启动环境

两次历史异常均出现在批量 F-dash 30 档第 28 个物理步、第 14 个显示帧。两次日志都报告期望代次 1、源目录存在、目标不存在、`publish_candidate`、Godot Error 1。失败后记录和候选目录均清理成功，磁盘仍为空槽。现场没有 Win32 原始错误码、占用句柄或进程归属记录。历史工具在首个前提失败时停止，保留了退出结果。[较早失败](../../p4-a/regression/earlier-public/f-dash/30/results.json) · [受审副本失败](../../p4-a/regression/f-dash/30/results.json)

本次无注入试验沿用上批已导入的公开副本。逐文件核对其 504 个源文件的 SHA-256 与受审清单一致，同时核对清单的 Git blob 与固定树一致。下表的目录名以相对路径表示。环境设置及清理顺序可在两个原始运行器中核查。[批量启动器](../../../../tools/p3_g/recovery_regression.py) · [双率子进程启动器](../../../../tools/p3_f/run_chain.py)

| 项目 | 批量运行 | 独立运行 |
| --- | --- | --- |
| 调用与工作目录 | 从仓库根运行 recovery_regression.py。外层在公开副本中依次启动 schema、reward、UI、F-chain、F-edges 和 F-dash 等子进程。 | 从仓库根启动 run_chain.py，仅执行 F-dash，Godot 使用同一个公开副本。 |
| 临时目录 | 外层为公开副本的 `build/g-regression-*`，F-dash 每档另建同一 build 下的 `panda-chain-*`。 | 每档在仓库根的 `build/panda-chain-*` 新建目录。 |
| APPDATA / LOCALAPPDATA | 外层原有各自独立的子目录。run_chain 启动 Godot 时将两者同时设为该档 panda-chain 目录。 | run_chain 同样将两者设为该档 panda-chain 目录。 |
| 其他临时设置 | TEMP、TMP 及三个 XDG 路径继承外层的五个独立子目录。 | 继承独立启动环境；本次 TEMP 与 TMP 指向同一已存在目录，三个 XDG 值未设置。 |
| 槽、日志及清理 | 每档私有的 `panda-chain-*/dash-slot`、引擎日志和临时配置，档间不复用。返回后清理该档目录，外层套件结束后再清理 g-regression 目录。 | 同样在档间销毁槽及其临时配置，运行结果和压缩轨迹写入指定输出目录。 |

两种启动方式的 30/144 档均通过 36 项断言，各走 2,624 物理步，显示帧为 1,312 / 6,296。四份完整轨迹解压后各 2,629 行、2,368,776 字节，每份均与受审提交中的成功轨迹逐字节相等。首次 CP-01 与随后 CP-02 的磁盘指纹分别一致。此次批量入口通过了 F-dash 后续的 F-store、F-restart。无注入复查到此结束。[批量两档](batch/comparison.json) · [独立两档](standalone/comparison.json) · [逐份对照](comparison.json)

## 第 28 步的失败、重试与重启

专项在固定树导出的工程上运行。Godot 使用原 F-dash 种子 3858、STORY 和走位，在第 28 步发出 E 打开正式确认窗口。测试主机在候选记录写毕、关闭、回读校验后，持有候选目录的 Win32 只读句柄并拒绝共享删除，待第一次确认返回再释放。每一对进程共享同一个临时槽，主机在两者退出后清理目录。独立运行命令为 `python tools/p3_final/cp03_trials.py --cp01 --project <已导入的修订工程> --godot <Windows Godot 可执行文件> --out <新输出目录>`。[CP-01 试件](../../../../tools/p4_a/cp01_probe.gd) · [Win32 运行器](../../../../tools/p3_final/cp03_trials.py)

| 观察点 | 实测结果 |
| --- | --- |
| 第一次确认 | `publish_candidate`，Godot Error 1，源存在、目标不存在，磁盘代次 0。清理记录返回 0，清理被锁目录返回 1，留下一个空 pending 目录。历史两次连候选目录也清理成功。 |
| 当局与窗口 | 时钟保持 0.4666666666666666 s，5/5 HP、100 能量、CP-01 ready、P-01 关闭，世界快照相同。确认窗保持暂停和选择资格，显示发布错误，原按钮可用。恢复事件及资源回执均为零。 |
| 解除锁后再次确认 | 同一按钮发布成功，窗口关闭，CP-01 active、P-01 打开。一次 checkpoint_reset 与一次 checkpoint_committed 指向同一指纹。磁盘留下代次 1 的 checkpoint.bin 和原空 pending。 |
| 新 Godot 进程 | 从代次 1 校验该文件并在合法出生点恢复 STORY，5/5 HP、100 能量、P-01 开放。主机对两进程间的实际 checkpoint.bin 重新计算 SHA-256，两次及四份正常轨迹的 CP-01 指纹均为 `15f6d54bbfe26445a55a9b3b672dd84c22d3a525bf656aea3f09890ded396a58`。 |

失败、恢复、读回共 12 项断言通过。受控试验的锁持续覆盖候选清理，解释了这次残留的空目录。现有证据不足以把两次历史失败归因于同类锁或任一环境差异。原 P3 偶发 CP-03 继续保留未归因状态。持久化运行代码沿用受审版本。本次也验证了主机缺省的 CP-03 入口，六进程、141 项断言、四次受控拒绝，六份原始轨迹与受审提交相等。[失败和重试](lock/confirm/results.json) · [重启读回](lock/restart-confirm/results.json) · [跨进程文件校验](lock/processes.json) · [CP-03 缺省入口对照](cp03-control.json) · [CP-03 历史记录](../../p3-final/cp03/README.md)
