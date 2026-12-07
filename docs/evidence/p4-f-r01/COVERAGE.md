# 本轮检查与历史回归

| 需求与可观察结果 | 核对入口 |
| --- | --- |
| M14、S06、EM10 · R5 三波 4/5/6，节点独立伤害、拦截、M15 按路径供能 | 出生点阻塞 30.5 秒后才释放，清完最后一波或节点被毁产生唯一实际终态。旧规则 179×2 也按原入口重跑。[波次专项](waves/README.md) |
| S04、IDEA-023 · R5-S 真空间和可选门 | 守护时东门挡闪避，清场才开放；宽三格走廊，21×17 实测，准备可退、入战封返、清剿后回访。两档各 29 项，1,021 步。[空间证据](space/README.md) |
| 5/6 初始敌人，保护、预算与实际子代 | 第一波核心仅保护一个射手，第二波复制上限 2/2/2。六体满额候选等待，真子代仍阻止结束。[参数](PARAMETERS.md) · [实际事件](waves/waves-30/trace.jsonl.gz) |
| 完成、净化、领取、回程和回滚 | 正式回放 capacity、unclaimed、skip_third、side_retry 分别记录领奖、放弃、未保存领取回滚及支线失败。[逐步结果](routes/comparison.json) · [新进程复访](storage/README.md) |
| CP-02／03 决定与跳过、旧槽保护、同窗口重试 | skip_both 真实失败回 CP-01；skip_third 回 CP-02。最终发布两次受控失败忠实保留当局生命、余额和有效槽。[事务证据](storage/README.md) |
| 旧终态与 v2 真实绝对时间 | 固定 P4-F 真实写出的两种 CP-02、两种 CP-03 和额外 P4-E 二进制。已领取继承，未领取旧档必须经支线取得。旧 HUD 残留的复现与修后证据。[存档核验](storage/comparison.json) · [HUD](space/hud-default.json) |
| R6 已接受项与 P-03 | low 3 HP 未取 F、七敌实际死亡和恢复，capacity 满复制，original 三敌对照。普通入场固定，极端仍为 22/44 步。实走 P-03 至 CORE ACCESS 并检查资源与冷却交接。[路线](routes/milestones.json) · [镜头](space/r6/summary.json) |
| CP-BOSS、主线胜利不依赖 F | 仅验证未访支线、5 HP 的既有数据契约和根净化。P4-G/H 正式玩法未启动。[契约试件结果](storage/win30/scope/scope/results.json) |
| P4-A、R4、R6、P3-E 原专项 | 996 项、27 项、53×2、278×2。原 R5 试件同点同刻击中东门，碰撞体名称变化已列出。[历史回归](waves/README.md) |
| P3-F/G 历史恢复专项 | 139×2、95×2、55×2；对照父提交同档位原始轨迹，并重跑 schema 与 reward 检查。[原始比较](recovery-history/baseline.json) |
| 性能、输入、验收边界 | 原生 1080p、Forward+、4×MSAA，正式双率逐步日志、冻结对象和开放风险分别登记。[窗口测量](window/README.md) · [输入清单](inputs.json) |

## 对照父提交的轨迹

六条同名正式驾驶均对照 P4-F 的完整 30 Hz 轨迹，144 Hz 与本版对应 30 Hz 逐字节相同。匹配键为物理步、事件种类以及同一步同种事件的出现次序，列出新增行、旧版独有行和每个变化字段的首次步号与次数。两端原始行可按键查阅。新增 unclaimed、side_retry 无同名父版路线。[比较工具](../../../tools/p4_f_r01/compare_routes.py)

| 路线 | 差异来源及预期结果 |
| --- | --- |
| [low](routes/baseline-diff/low.json) | 未领 F、跳过 CP-02。波次清场替代原 30 秒，提前到达 CP-03。以 3/5 打七敌，死亡后读回 CP-03，零复制完成 P-03。 |
| [capacity](routes/baseline-diff/capacity.json) | 旧路线在 REST 净化并领取，新路线先以五格记录 CP-02，再到 R5-S 清剿与领取，回到主线以六格记录 CP-03。新移动与瞄准输入、受击与资源、回程时刻及地图状态随之变化。 |
| [node_retry](routes/baseline-diff/node_retry.json) | 保留一名节点攻击者，射杀其他威胁，等到节点毁坏后从 CP-02 重打。另一代的绝对开战、终态、出生及射击事件按三波实算，R6 一子代清场。 |
| [skip_third](routes/baseline-diff/skip_third.json) | 领取支线容量后明确跳过 CP-03，R6 死亡回 CP-02，恢复五格及支线未完成。 |
| [skip_both](routes/baseline-diff/skip_both.json) | 两个可选点均跳过，R5 更早取三波成功，R6 死亡仍回有效 CP-01。 |
| [original](routes/baseline-diff/original.json) | 经三波 R5 到原三敌 R6，使用同一 P-03 交接；存档及上下游事件绝对时刻随 R5 时长变化。 |

逐物理步保留输入投影、相机、阵容、弹道、碰撞、生命、能量、任务、预约、门和完整世界快照。PROCESS 增加两道支线门，R5-S 引入横向换帧。v2 改变档案字段、指纹及附带这些数据的回执。不同驾驶时序会让后续有效事件移至不同步号；专项另对照同初态的 R6 镜头、原始战斗事件和 P3 恢复链。旧驾驶原样运行遇到已被替换的规则时仍保留失败断言与早停后的实际执行边界。[原样失败](prior-routes/checks.json)

## 最终验收记录

M14、M15、S06、EM10 对应的 R5 三波守护及 S04、IDEA-023 对应的 F 独立支线均通过用户实际试玩，无补充意见。原版六项通过继续有效，R01 固定提交增量独立复审通过。各项来源与开放风险见 [P4-F 最终归档](../p4-f/ARCHIVE.md)。
