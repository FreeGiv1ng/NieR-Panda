# P5 Wave 2 · 正式视听与综合工程验收

> 本页为历史记录。执行旧版试玩或复测命令需另行检出[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。正常游玩请按[正式版说明](../../../README.md)启动。

> 2026-12-13 补记。固定提交 `648999648230ab0cbb2a21a07f0d7eca5a1c9c60` 的增量独立复审确认 W1-01、W1-02 及 D～F 工程主体通过。P5-W2-01 经复现、修复和专项回归关闭。用户已接受本机视听优化并确认 P5-G 合并验收。[最终归档与风险关闭](../p5/ARCHIVE.md) 取代下文当时的待验状态。

2026-12-08。增量基线为 Wave 1 独立复审提交 `2d6b5bb687f05037795059be01aafce3c6d59482`。Wave 1 的用户接受及两项修订归档于 `932b65750cf5cba92e6c8a2073795c5e43e615fb`，Wave 2 工程版本为 `0e3093afa400be2b21f83324ea85cce0b9f63c0c`。P5-D/E/F 已获用户实施授权，以下结论为工程验证。Wave 2 实际艺术、听感验收与独立复审待完成。[Wave 1 收束](../p5-wave1/FINAL.md) · [开发路线](../../ROADMAP.md)

## 实施与边界

| 批次 | 正式入口覆盖 |
| --- | --- |
| P5-D | CLEANER 的实际移动、付费闪避、射击、受击、死亡解体。真实敌体准备／重组、命中、白锥及绝对保护、被击破与瓦解，Y 弹抵消、感染格净化、递归贴地流与真实再感染。沿用门禁几何瓦解、三处传输抽离和抵达重组，增加实际记录的检查点反馈。Boss 三阶段、B05 橙紫弹道及同色发射端短反馈。最终锁定后按实际结果播放核心分层解体与感染依赖图。 |
| P5-E | SA-01～12、AMB-01～04 接入正式入口。三香分开蓄力、锁线与首轮发射，十一轮合用短喷发。声音模式包括空间普通战斗、独立关键声及环境声，八个同时音效席位以及高频限流。四区环境另占一个播放实例，清除上一代次和暂停中的旧世界声。 |
| P5-F | 按 DEC-130 路由三轨、单实例、循环、暂停继续、换区、战败及重试、报告与退出。原声和参考改编未进入工程。正式三轨皆静默。循环、暂停续播与切换由隔离的 P2-F 原创信号实测。[资源与许可](RESOURCES.md) |

房间传输沿用既有固定时长与控制锁定。在 P-02 抽离中重复 E 或 Esc 不重复触发，也不改变状态。终局 Esc 只结束纯表现。真实胜利、世界净化与持久化均已在之前结算或尝试。记录拒绝时仍有报告，点击重写只执行既有事务。关闭窗口请求在终局演出期间直接显示同一报告，之后由正式退出逻辑处理。

## 综合回归

| 验证 | 结果 |
| --- | --- |
| Windows 六格整线、自然终局 | 169 项、15,091 步。真实 CP 发布拒绝保护、R6 真死亡恢复、三处单向传输、三阶段 Boss、33 弹 B05 和实际锁线后躲避。胜利时注入真实存档代次冲突，终局自然播完并展示失败报告，再次实际发布，完成档只前进一代。软件返回释放房间与账户，可从完成档重开报告。[整线断言](checks/native-six.json) |
| 五格整线、重复跳过终局 | 134 项、12,856 步。省略 F 和两个可选记录点，真胜利后连按两次 Esc，报告仍只出现一次。发布拒绝与独立重写语义同上。[跳过断言](checks/headless-five-skip.json) |
| 相同六格路线的终局对照 | 自然和重复跳过各 154 项、15,090 步，真实完成档的 SHA-256 相同。两轮均保留发布拒绝后仅重写一次的路径。[同输入对照](checks/finale-equivalence.json) |
| 回染专项 | 50 项、3,305 步。R3 在实际保留源头的情况下付费净化西片，预警后恢复 21／13 格、反馈一次实际回染，真实死亡后从 CP-01 回滚，临时视效和声音清理。[Windows 断言](checks/native-reinfection.json) |
| W1-R01～03 与输入 | 原生恢复专项 24 项、997 步，真实 WM_CLOSE 退出取消、读档拒绝、重试和普通暂停。菜单与留边、焦点、坐标、存档入口专项 21 项，1000×800 客户区、120 DPI。[原生恢复](checks/native-recovery.json) · [输入](checks/input-120dpi.log) |
| 确认退出 | 从活动 CORE ACCESS 打开正式退出确认并确认。旧房间、资源账号、环境和声音实例在退出前释放。[原生日志](checks/exit.log) |
| 真实 WASAPI | 14 项。48 kHz，两次实际循环回绕，Esc 时音乐位置继续，战败保留 Boss 曲目，恢复到实际 CP-BOSS 的入口曲目。归档日志含试听隔离、许可拒绝、原音拒绝和正式缺轨。正式 SFX 录制约 4.2 秒，含检查后首段执行、净化、能力失败、闪避和初段战斗。录音仅含 SFX 总线。[原生音频断言](checks/audio.json) · [音效总线样本](media/formal-sfx-capture.wav) |

六格整线的临时视效池峰值 24、返回软件后当前实例 0。整线记录四个 AMB 起播、音效并发及拦截次数，实测声音与画面取样用于工程核验。用户对压力、音画节奏和听感的判断仍待集中试玩。

## 代表画面与性能

- [P-02 抽离](media/11-transfer_departure.png) · [抵达重组](media/11-transfer_arrival.png) · [R3 实际回染](media/16-reinfection.png) · [CLEANER 战败解体](media/17-cleaner-breakdown.png)
- [Boss 第二阶段](media/14-core-phase-2.png) · [B05 锁线](media/15-B05-lock.png) · [B05 实弹](media/15-B05-B05.png)
- [胜利后 CORE 分层解体](media/12-core-breakdown.png) · [根净化传播与终局过渡](media/13-infection-network.png) · [真实写入拒绝报告](media/10a-report-pending.png)

Windows RTX 5060 Laptop GPU、Godot 4.7.2、Vulkan Forward+、4×MSAA、1920×1080 客户区、120 DPI。关闭 VSync，用确定性回放在 Boss 战采集实际的绘制完成间隔，并另外记录 B05。样本包含部分截图写入及普通系统调度。峰值与 PV-RISK-011 继续跟踪。P6-C 仍按 1080p 稳定 60 FPS、P95 ≤16.67 ms、P99 ≤25 ms及长时回收验收，三条正式音乐许可尚缺。[性能数据](checks/performance.json) · [Boss 样本](checks/boss-draw-1080p.json) · [B05 样本](checks/b05-frames.json)

| 负载 | 间隔数 | P95 | P99 | 最大间隔 |
| --- | ---: | ---: | ---: | ---: |
| Wave 1 Boss 同口径历史数据 | 900 | 2.597 ms | 3.594 ms | 52.290 ms |
| Wave 2 Boss | 900 | 1.620 ms | 1.873 ms | 53.517 ms |
| Wave 2 B05 预警至短暂尾段，活跃弹体峰值 33 枚 | 294 | 1.727 ms | 16.678 ms | 54.346 ms |

固定步回放中曾出现退出时 WAV 播放对象滞留。调整为主动停声、解除音频流引用并允许驱动处理清理；快速回放退出也在实时时钟上为混音线程留出处理时间。最终原生和无界面回归未再报告这类退出警告。

## 复现

在工程根准备独立输出目录。以下命令用安装的 Godot 4.7.2 控制台程序执行。原生回放避免与第二个原生窗口同跑；同时采集焦点、截图或绘制间隔时分别运行。

```powershell
& $godot --path . --disable-vsync --fixed-fps 60 --script res://tools/p5_wave2/route.gd -- $out "$out/slot" formal all-retry
& $godot --headless --path . --fixed-fps 60 --script res://tools/p5_wave2/route.gd -- $out "$out/slot" readback omit skip-finale
& $godot --path . --disable-vsync --fixed-fps 60 --script res://tools/p5_wave2/route.gd -- $out "$out/slot" readback reinfection
& $godot --path . --fixed-fps 60 --script res://tools/p5_wave2/recovery_check.gd -- $out "$out/slot" readback
& $godot --path . --script res://tools/p5_wave1/check.gd -- $out
& $godot --path . --max-fps 120 --script res://tools/p5_wave2/audio_check.gd -- $out
```

每次使用独立输出目录及相应试档。已授权范围至 P5-F。[集中试玩步骤](PLAYTEST.md)
