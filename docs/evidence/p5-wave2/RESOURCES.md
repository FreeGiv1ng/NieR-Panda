# P5-D/E/F 资源与许可

> 本页保留 Wave 2 交付时的登记。2026-12-13，用户接受本机三首课程试听和公开工程缺轨静默，关闭 D09。再分发权限不变。新版混音与两类入口见 [P5 资源与混音](../p5/ARCHIVE.md#sound)。

## 量产视觉与声音

三维表现复用项目的格溶解材质、碎片 Mesh、CLEANER、PANDA CORE 分层模型、炮弹、门禁与房卡资产。感染依赖图由项目正式节点和边绘制，字形沿用工程已附 OFL 的 Noto Sans SC 与 IBM Plex Mono。证据为独立试档运行截图和一次只录 SFX 总线的录音。来源与字体再分发见 [Wave 1 资源登记](../p5-wave1/RESOURCES.md)。

36 件 16 位单声道 48 kHz PCM WAV 为本轮授权下用数学波形、固定种子噪声生成的项目原创内容。可以随工程及构建包分发。未采用外部录音、历史原声、受限改编、第三方曲谱或采样包。生成器和文件均随提交保留。[生成器](../../../tools/p5_wave2/synthesize_audio.gd) · [声音文件散列](checks/sfx.sha256)

| 编号 | 放音资源及真实触发 |
| --- | --- |
| SA-01 玩家射击 | `shot`，确认玩家弹实际生成。 |
| SA-02 敌方攻击 | `enemy`，普通敌成功发弹批和 Boss 普通攻击；`charge` 由 B05 实际进入蓄力触发，`b05` 由第一轮实弹触发并覆盖本循环的密集发射。 |
| SA-03 命中与阻断 | `hit`、`block`、`wall`，区分有效命中、真实白锥／保护或 CORE 阻挡、墙击。 |
| SA-04 消弹及瓦解 | `cancel`、`fragment`，真实抵消与目标死亡。 |
| SA-05 主动闪避 | `dash`，能量正式扣除且请求通过。 |
| SA-06 净化脉冲 | `pulse` 为实际释放，`clean` 为实际发生净化结果。 |
| SA-07 能量反馈 | `graze`，核对实际能量增量。 |
| SA-08 能力失败 | `energy_low`、`cooldown`、`ability_dual`。仅对实际被拒绝的主动请求播放，统一节流窗口 0.38 秒。 |
| SA-09 生存及危险 | `hurt`、`low_life`、`warning`、`reinfect`、`lock`、`failure` 对应真实受伤、新入濒死、守护／部署或再感染预警、实际回染、B05 锁线、死亡或守护失败。 |
| SA-10 功能节点 | `node`、`commit`、`repair`。真实门禁、功能节点、检查点成功和实际恢复／扩容。 |
| SA-11 剧情及重大事件 | `story`、`transfer_out`、`transfer_in`、`phase`、`final`、`report`，真实剧情中断、过渡、Boss 事件、根净化及初次显示报告。 |
| SA-12 界面交互 | `ui`，软件和数字世界模态窗中的有效按钮。 |
| AMB-01 | SCAN ACCESS，稳定系统运行。 |
| AMB-02 | DATA SECTOR，轻量数据流。 |
| AMB-03 | PROCESS SECTOR，规律计算脉冲。 |
| AMB-04 | CORE SECTOR，克制异常与失稳。 |

## 正式 BGM

DEC-130 指定三首对应的 8-bit 改编。逐首原作品身份、历史本机候选、权利主体缺口与用途见 [Wave 1 逐曲登记](../p5-wave1/RESOURCES.md#三首音乐的只读本机盘点)。三份参考改编的来源和原作品权益链未证实，游戏内使用、改编、GitHub 与构建包再分发和署名条件均待书面核验。三条逻辑音轨具备完整映射，截至本批实际接入 0 首。正式工程对三条均进入静默。D09 继续开放。[正式裁决](../../DECISIONS.md#dec-130)

WASAPI 的循环与回绕验证复用 P2-F 原创一秒 P2F-SINE-01，通过独立的验证播放器输入三轨状态。测试仅验证播放机制，未把信号登记成正式 BGM，也未录入正式音效样片。[原样及许可](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/audio/FIRST_LOOK.md) · [本批 WASAPI 验证](checks/audio.json)
