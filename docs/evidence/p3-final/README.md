# P3-FG-Final 最终收束

**最终状态（P4-A 开工补记）**　收束固定提交独立复审通过，P3 完成正式验收。下文为收束时执行的原始记录。[最终独立复审范围与限制](review.md)

本批从 G 的固定提交 [c7cb3cda34f13ef5b00180cd0f81d6f413374521](https://github.com/FreeGiv1ng/NieR-Panda/commit/c7cb3cda34f13ef5b00180cd0f81d6f413374521) 开工。Codex 在 Windows x64、Godot 4.7.2 Stable 上补完 F-R01、检查点能量台账及回归。ChatGPT 对 F、G 原固定版的主体复审和用户七项集中试玩已完成。用户接受本次 P3 限定性能移交，最后这份修订的独立复审待执行。[复审、试玩和阶段决定](review.md) · [P3 各固定版及剩余风险](../p3/README.md) · [P4 九项接入契约](../../GAME_ARCHITECTURE.md#p3-g-移交给-p4-的接口)

## F-R01 的正式改动与真实恢复

单槽仍在同目录完成写入、关闭、读回、验证，再发布下一代目录。失败结果的 `diagnostic` 及存储对象的 `last_write_failure` 记录阶段、可得的 Godot Error、预期代次、源和目标存在性、正式槽前后状态与指纹，以及候选清理的返回码和残留状态。实际发布失败也写到引擎日志。确认窗口沿用简洁反馈，诊断中没有绝对路径或存档正文。[存储实现](../../../scripts/recovery/checkpoint_store.gd)

原 F 的 144 档日志中，首个错误为 CP-03 的 `publish_candidate`，139 项断言出现 16 项失败。该日志在 G 固定树中的 Git 原始字节 SHA-256 为 `85e942886e2735b698b09ffebc1159070cba1abd33574b0182934b0c0d34c5b6`。本批先在 G 固定树重跑 F 主链，两率均复现原成功轨迹，再从修订树实跑。原偶发失败未复现，根因仍未确定。[历史失败](../p3-f/chain/locked/144/engine.log) · [修订前复跑](before/f-chain/comparison.json)

CP-03 专项在合法路线中先记录 CP-02，再领取 F 并到达 LINK-05。宿主仅在候选验证完成后持有该隔离目录的 Windows 句柄，直到正式改名操作返回。三条路线和重启共 6 个实际进程、141 项断言，产生 4 次真实发布拒绝。两次连续失败时旧档仍为第 2 代 CP-02、3/5 HP；当局保持 4/6 HP、72.26666666666678 能量、F 已领、R6 未开。错误为 Godot Error 1，源存在、目标第 3 代不存在。清候选文件返回 0，清仍被试件打开的目录返回 1。[确认现场](cp03/final/confirm/results.json) · [完整专项与首轮失败](cp03/README.md)

| 失败后的操作 | 当局与重新启动的结果 |
|---|---|
| 同一确认窗口直接重试 | 解除受控阻挡后发布第 3 代 CP-03。此时才提交 6/6 HP、100 能量及 R6 门禁；新进程从 LINK-05 读回同一指纹。 |
| 取消 | 当局保留领取过的 F 和重新选择资格，R6 仍关闭。新进程恢复旧 CP-02。 |
| 明确跳过 | 只放行当局 R6，生命与余额保持，仍从 CP-02 重启。两种退出路径得到相同 CP-02 磁盘指纹。 |

主链、补充链和综合链现在在必要的检查点事务未成功时保存现场、返回失败并停止该路径。另用主链的实际候选创建故障测试执行器：在必需的 CP-03 确认处，以错误 12 结束，92 个已执行断言中仅有首次失败，记录 4,678 步、有效旧档和清理结果。负例退出码 1 符合预期；CP-03 发布拒绝则由上面的独立专项覆盖。[中止现场](branch-stop/30/results.json) · [实际错误日志](branch-stop/30/engine.log)

## 检查点能量与轨迹回归

存储成功后，当前账户通过 `checkpoint_reset` 一次设置目标余额。该行保存检查点、指纹、代次、时刻、流水号、原值、目标和实际增量。`checkpoint_committed` 携带相同指纹及流水号。失败、取消、跳过均没有成功重置行。重试进入新代账户时以磁盘配置开账，保留 100 能量基线。[账户及实现](../../../scripts/combat/shared_energy.gd) · [能量专项](energy/README.md)

G 第 7 代的 CP-02 在 0.8666666666666677 秒生成第 53 笔流水，78.60000000000032 → 100，实际增加 21.39999999999968。CP-01 第 1 代第 29 笔在满额时记录 100 → 100。独立审计逐笔衔接 13 代账户的 5,041 条流水，核对每个物理步的余额与磁盘指纹。R5 额定供能 1,950，实际入账约 24.1667、溢出约 1,925.8333。16 次射击、8 次净化、2 次闪避照常支付。[最终综合审计](regression/g-chain/audit.json)

| 60 Hz 物理，30／144 模拟显示 | 每档物理步 | 每档断言 | 每档新增的检查点流水 |
|---|---:|---:|---:|
| [F 主链](regression/f-chain/comparison.json) | 4,713 | 139 | 4 |
| [F 补充边界、H/F 回滚及低血](regression/f-edges/comparison.json) | 6,355 | 95 | 3 |
| [CP-03 高速经过与主动选择](regression/f-dash/comparison.json) | 2,624 | 36 | 2 |
| [G 综合链](regression/g-chain/comparison.json) | 3,208 | 55 | 2 |

四组在各自两种显示率下完整逻辑轨迹逐字节相同。对 G 固定版的历史轨迹逐行比较，核验新增重置对应的快照、金额与所关联的提交后，还原同账户后续序号。两率共 33,932 行，其余字段全部一致。G 新双率轨迹 SHA-256 为 `9516fb9d8e0ebc53c84d90d5c643e82cab4dc606d2e92d267451e0971bea94a8`。[八份逐字段复算](regression/trace-delta.json)

## 单槽、原生窗口和前序检查

- 单槽再次执行 57 个进程和 35 项断言，覆盖发布前、发布后两个真实进程终止点。快照语义 38 项、三处 H 和晶体、检查点 UI、教学重启另有实测。十二轮恢复结果保存在 F 主链的 release 数组。[存储原始结果](regression/f-store/transactions.json) · [语义](regression/schema_checks.log) · [奖励](regression/reward_checks.log) · [主链结果](regression/f-chain/30/results.json)
- 两个前台 Win32 游戏进程共 40 项断言、25 个状态样点，覆盖 E、取消、实际候选创建失败、同窗口再确认、持键载入和退出重启。当前设备 125% DPI。确认重试到合法控制／首次绘制为 8.839／11.383 ms；重启后点击继续为 7.790／9.361 ms。此次为工程输入回归。七项用户试玩结论来自用户先前的实际操作。[Win32 原始输入与计时](native/attempt-01/run.json)
- A/B/C 和历史查看器共 25 个进程；D 每档 502 步、69 项断言，并复跑 C-Final；E 每档 103 个场景、13,823 步、278 项断言。其适用运动、战斗、闪避及任务历史轨迹保持一致。[前序进程](regression/abc/checks.json) · [D/C-Final](regression/d/comparison.json) · [E](regression/e/comparison.json) · [历史对照](regression/history.json)
- 干净公开副本以固定 G 为基线，只覆盖本批工程和测试文件。479 项运行输入逐件记录 Git blob 和 SHA-256，含 56 个保持原 blob 的 P2 资产。原生试件列有 299 个输入，其中 291 个与公开清单对应，另 8 个为该清单记录的导入器生成的历史查看器 UID。[公开来源](source/inputs.json) · [生成项](source/generated.json) · [原生试件清单](native/attempt-01/sources.json)

本次修订限于存储异常路径、检查点成功观察和验收工具。未重复 G 的整套 GPU 压力及 CORE 像素对照。限 60 的 P95 未达到 16.67 ms，83.121／99.348 ms 两次长帧仍未归因；P6-C 维持 D02 原门槛。1.50 格作为 P4-G 移动阻挡实施起点，合法后方贴体仍有 0/520 玩家可见像素、500/799 危险 N 可见像素。D05 倾向 B、守护同弹归属、D06/D07 分别保留原责任。物理断电、正式发布环境及长期回收继续跟踪。[限定接受和历史测量](review.md)

## 复现

在本批固定提交、仓库根目录执行。使用新的输出目录；GODOT_EXE 指向 Windows Godot 4.7.2 主可执行文件，以便终止实际子进程。原生输入试件需取得前台。下列命令中 `$project` 指公开副本，`$out` 指本次复现的绝对输出目录。

```powershell
$project = Join-Path $PWD 'build/final-repro-project'
$out = Join-Path $PWD 'build/final-repro-evidence'
python tools/p3_f/regression.py --prepare --ref HEAD --project $project --out $out --godot $env:GODOT_EXE --suite d e abc
python tools/p3_g/recovery_regression.py --project $project --out $out --godot $env:GODOT_EXE
python tools/p3_f/run_chain.py --project $project --godot $env:GODOT_EXE --script res://tools/p3_g/integration.gd --out "$out/g-chain"
python tools/p3_g/audit_integration.py "$out/g-chain" --out "$out/g-chain/audit.json"
python tools/p3_final/compare_traces.py $out --out "$out/trace-delta.json"
python tools/p3_final/cp03_trials.py --project $project --godot $env:GODOT_EXE --out "$out/cp03"
python "$project/tools/p3_f/native_recovery.py" --godot $env:GODOT_EXE --out "$out/native"
python tools/p3_f/run_chain.py --project $project --godot $env:GODOT_EXE --script res://tools/p3_final/branch_stop.gd --out "$out/branch-stop"
```

最后一条是中止负例，预期退出 1，`results.json` 仅含一项 CP-03 提交失败。原始异常、首次未能阻止改名的隔离试次和全部最终复跑各自保留。
