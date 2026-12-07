# P4-G-R01 需求、输入与原始记录

所有双率回放以 Godot 4.7.2 Stable 和物理 60 Hz 驱动，30／144 Hz 的通过结果以下列 JSON 和完整 gzip 为准。定向试件与正式主线输入分开。故障试件仅由 Windows 持有候选目录句柄拒绝最终改名。

| 需求 | 原始证据 |
| --- | --- |
| B01～05、十一轮真实时间和速度、锁定后移位、Y 抵消、N 保留、扫墙、玩家出生重叠、普通受伤保护、实付闪避、同刻脉冲及终态撤销 | [双率散列](combat/boss/rates.json) · [全部 261 项](combat/boss/boss-30/results.json) · [原始流程](combat/boss/boss-30/trace.jsonl.gz) |
| 四处直接 E、重复输入、旧档、可选跳过及准备区可回返 | [正式整线 526 项](routes/comparison.json) · [两点跳过与独立跳过 CP-03](skips/comparison.json) |
| 受控发布拒绝、当局保全、再次 E、放弃 CP-02 或 CP-03、回滚未保存 F | [每档三种可选点故障](optional/comparison.json) · [实际 CP-02 故障](optional/win30/retry02/engine.log) · [实际 CP-03 故障](optional/win30/abandon03/engine.log) |
| 真实 v1 五容量与 v2 六容量旧档、CP-BOSS 关闭、失败后继续按 E、成功回执以及多进程读回 | [每档五个进程 59 项](checkpoint/comparison.json) · [原档](checkpoint/win30/lock-six/write/denied-1.bin.gz) · [成功代](checkpoint/win30/lock-six/write/commit-0000000000000004.bin.gz) |
| 最终根净化、唯一胜利、终局写盘拒绝及跨进程继续 | [终局事务](completion/comparison.json) |
| 受影响历史规则 | [A、R4、R5、资源与 R6](combat/history/checks.json) · [P3-F/G 恢复链](recovery-history/baseline.json) · [旧确认窗预期差异](attempts/README.md) |
| 原生窗口与冻结输入 | [真实绘制间隔和截图](window/README.md) · [运行输入及冻结资产](inputs.json) |

父版到 R01 的轨迹变化涵盖四类。取消确认界面会减少实际暂停步与 Enter 输入并移动同一真实任务的逻辑时刻。未记录时的跳过事件现在发生在 P-02 成功或 R6 开战，准备区不受影响。B05 事件由九枚增至 33 枚，每枚仍记录真实运动、抵消、伤害与退出，随后资源和走位存在实差。固定驱动按实际屏幕投影重新计算输入。保留父版本和本版完整字段与对照，不用删字段制造一致性。[固定父版路线](../p4-g/routes/README.md) · [实际轨迹差异](analysis.json)
