# CP-BOSS 发布与跨进程恢复

Windows Godot 4.7.2 Stable，物理 60 Hz，固定显示 30 / 144 Hz。每档五个独立进程、55 项检查，五对完整 JSONL 解压后逐字节一致。[双率比较](comparison.json) · [正式流程驾驶](../../../../tools/p4_g/checkpoint.gd) · [主机文件锁与比较](../../../../tools/p4_g/checkpoint_trials.py)

| 来源与操作 | 实际结果 | 原始记录 |
| --- | --- | --- |
| 原 P4-F v1 的五容量 CP-03 | 新进程按「继续游戏」恢复旧档，实战七敌 R6，使用 P-03。CORE ACCESS 入口保留生命、能量及冷却。向北闪避受门阻挡，返回中央取消后重开确认，保存成功才把生命修满 5、能量补至 100 并开放 B。新 v2 存档保留旧定时守护来源。 | [来源](win30/old-five/input.json) · [完整断言](win30/old-five/write/results.json) · [二进制指纹](win30/old-five/write/slots.json) · [新进程恢复](win30/old-five/reload/results.json) |
| R01 v2 已领 F 的六容量 CP-03 | 新进程恢复支线权益，同路径实际完成 R6。发布 CP-BOSS 时主机持有已通过内容校验的候选目录句柄，Windows 拒绝改名，Godot 错误 1。候选文件成功清理，目录因句柄仍在而未能清除。第 3 代有效存档的散列、生命、能量、时钟、任务、世界、门、确认窗口、回执和恢复次数保持原值。 | [来源](win30/lock-six/input.json) · [系统错误与清理](win30/lock-six/write/engine.log) · [拒绝前后及原窗口重试](win30/lock-six/write/results.json) |
| 释放句柄，在原窗口再次确认 | 单次发布第 4 代，修满 6/6、能量 100。一份新进程从拒绝当时复制的文件恢复第 3 代 CP-03，另一份从成功发布的文件恢复第 4 代 CP-BOSS。 | [拒绝时保全的原档](win30/lock-six/denied-old/results.json) · [成功后恢复](win30/lock-six/reload/results.json) · [原档及新档指纹](win30/lock-six/write/slots.json) |

两个第 4 代档均由正式 R6、P-03 和确认窗口产生，继续游戏后位于 CORE ACCESS (0,1.5)。根仍感染，B 场三格主体已就位，Boss 攻击时钟尚未启动，暂无敌弹或附属。门已开放，检查点无二次领取资格。两组路径通过原有 v1/v2 严格校验，格式无新增字段。跨进程检查实读 Godot Variant 二进制。[5 HP 战前档](win30/old-five/write/commit-0000000000000004.bin.gz) · [6 HP 战前档](win30/lock-six/write/commit-0000000000000004.bin.gz)

首次六容量测试在打完 P-03 后沿用门户的场景标签，跳过了驾驶器的锁定分支。Godot 正常写入，主机监测报 `missing lock 1 request, exit=0`，该次没有产生拒绝。保留当次实际断言和全程轨迹，修正驾驶器标签后重新实测。历史 CP-01/03 的两类非注入偶发失败仍未归因。[首次六容量断言](attempts/host-lock/results.json) · [首次轨迹](attempts/host-lock/trace.jsonl.gz)
