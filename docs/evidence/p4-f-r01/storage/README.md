# 检查点、波次终态与 F 迁移

Windows Godot 4.7.2 Stable，60 Hz 物理。30/144 档各启动 14 个新版进程，各通过 441 项断言。每档 13 份完整游戏轨迹合计 149,645 行、208,897,972 字节，逐对解压、校验 CRC、比较全部字节一致。第 14 个进程只检验未来检查点及完成档的数据契约。另用 P4-F 固定版两个进程真实写出四份旧档，133 项原断言通过。[双率逐对比较](comparison.json) · [数据契约](win30/scope/scope/results.json)

## 正式档案

- 新主线使用快照版本 2、配置 `p4-f-r01`。槽封装、校验和、原子发布、代数及世界层版本沿用原规则。新版记录首次成功的绝对逻辑终态和真实开战时间，保留六段完整度。R5 要求 3/3、已封闭的必要名单、节点存活、无截止和无传播余量。R5-S 有独立的世界及任务终态，需要 2/2。检查点处已经清除活体，保存成功结果。[校验器](../../../../scripts/recovery/checkpoint_schema.gd) · [候选及恢复](../../../../scripts/recovery/run_recovery.gd)
- 世界层沿用 `REST.F` 键保存文件感染状态，`spent.Capacity` 与最大生命 6 必须同时成立。正式游戏把文件、晶体与脉冲判定绑定在 R5-S。旧档继续时从经过 v1 校验的数据导出 `inherited_capacity`（none、cleansed、claimed）与 `inherited_timed_guard`。这两项只在新成功写入时落盘。旧净化资格保留，未领取者仍要完成支线并接近晶体。旧已领取者无论新支线进度如何都保持已领取。新游戏清除继承标记。[世界位置及资格](../../../../scripts/world/infection_world.gd)
- 旧 R5 的 `guard_completed` 仍要求 v1 的 30 秒任务历时、截止余量 0 和存活节点。29.9 与 30.1 秒均被拒绝。新旧守护在 v2 中由终态原因、字段集合和来源位一致判别。旧版已经成功的 R5 可回访，守护时钟、供能和部署均停止。新完成的守护使用 `guard_waves_completed`；2/3、错误总波数、伪造的旧截止、零完整度、起止倒置等均被拒绝。锁定路线的开战为 15.183333333333668 秒，最终清场为 24.565442424914217 秒。[旧 CP-03 及边界](win30/legacy-read/full-cp03/results.json) · [新守护边界](win30/locks/locks-reload/results.json)
- 单独构造未访 R5-S 的五容量存档候选，验证原有 CP-BOSS 及全局净化后的完成档均可通过。根传播清除 F 感染不会发放容量；给该候选额外设置六容量被拒绝。这里未执行正式 Boss 玩法。[契约试件](../../../../tools/p4_f_r01/storage_scope.gd)

## 真实 v1 二进制

从 `627873f8457a34d38ab9fe3b74a263351a14d2e3` 的 635 项输入清单逐项核对旧副本 SHA-256。以旧游戏正常教学、清剿、REST、R4 和固定守护流程，在原窗口写入旧代 2、3。四份 gzip 均包含原发布文件的全部字节。[旧满容量路线](legacy-write/full/results.json) · [旧五容量路线](legacy-write/five/results.json)

| 旧槽 | 净化与领取 | 原始 SHA-256 |
| --- | --- | --- |
| CP-02 | 已领取，6 容量 | `ac76f426f6634e01fcacd036ae1b99cdc17699debe89c0b7c776108852c47356` |
| CP-03 | 已领取，6 容量 | `99fc9c87f96cd22661715baf93149dfcf05d6d6f3bd57388b24d65b0a698c4cd` |
| CP-02 | 旧文件已净化，5 容量 | `2decff6e8fb6b64689f98ba40b51321873a4a1f09c62b875bebe06ce2dcc0572` |
| CP-03 | 旧文件已净化，5 容量 | `90ecb123bed2b3b8c37570c22f9cd4b227e3ae9595eea6ecac009c5467e233a7` |

两种旧 CP-02 在新进程恢复后，REST 均无 F 或晶体实体。实走 R4、清剿三波 R5，跳过支线，从 CP-03 正常发布 v2。再次启动新进程读回各自文件、回访 R5、清两波支线、脉冲并接近晶体。原五容量可领一次，原六容量保持；进入 R6 实际死亡后，回到各自 CP-03 保存状态。两种旧 CP-03 另从原文件直接进入相同检验。每次读取后均校验原代文件字节。P4-E 已归档的 5,688 字节、散列 `48db19888d1d90b3e97bf9854b396d30b90dd3825b3d233e430510b22df6c643` 也以独立进程实际回访 R5、战斗、接近奖励、死亡恢复。[旧五容量转新代](win30/legacy-read/five-cp02/slots.json) · [旧六容量转新代](win30/legacy-read/full-cp02/slots.json) · [P4-E 原档在 R01 的实际读回](win30/legacy-read/archived-cp03/results.json)

## 新档、回滚与真实发布失败

新局分别在完成支线领取及完成支线未领取的状态保存 CP-03。两个新进程分别核对磁盘散列，读回后回访已清支线，无重复部署。未领取者真实接近后领取，七敌 R6 真实死亡恢复到原五容量、支线已清且奖励可领；已领取者再次接近保持六容量，死亡后仍已领取。[未领取档的读回及回滚](win30/unclaimed/unclaimed-reload/results.json) · [领取后保存的读回及回滚](win30/locks/locks-reload/results.json)

两次事务均在候选写完且生产读回校验通过后，用实际 Windows 目录句柄拒绝最终改名，Godot Error 1、`publish_candidate`。拒绝前后检查点代数及指纹、任务和世界、生命、余额、确认资格、门禁及提交/资源回执计数逐项一致。清理未发布文件成功，受锁空目录当时无法移除。记录旧档原始字节后释放句柄，原窗口再次按“修复并记录”，每处各成功一次。另各启一个进程从拒绝时保全的原始二进制恢复旧槽，提交后的新进程恢复新 CP-03。[两次原始诊断](win30/locks/locks/engine.log) · [CP-02 拒绝时的旧槽](win30/locks/denied-1/results.json) · [CP-03 拒绝时的旧槽](win30/locks/denied-2/results.json)

| 被拒发布 | 当时有效点 | 当局生命、能量 | 原窗口重试 |
| --- | --- | --- | --- |
| CP-02 | 第 1 代 CP-01 | 1/5、70.2666667 | 第 2 代 CP-02，3/5、100 |
| CP-03 | 第 2 代 CP-02 | 5/6、70.2666667 | 第 3 代 CP-03，6/6、100 |

第 2、3 代成功槽 SHA-256 分别为 `ee28937102cc317b5090fdb289d37629b58a8243ead78472cd51bf484086b484`、`fbe15f39e143435c1beb0fd2170ec7a8b197244f4c2e884a5e95d05489f0cdb3`。过去的非注入 CP-01、CP-03 偶发发布失败仍未归因。[已发布二进制清单](win30/locks/locks/slots.json)

## 复现

使用已导入的隔离工程及 Windows Godot 控制台版。先用 `storage_trials.py` 的 `--stage legacy-write` 指定固定 P4-F 副本。新版的 `legacy-read` 以该目录为 `--legacy` 输入，`locks`、`unclaimed` 各自独立。每项分别运行 `--rate 30` 与 `--rate 144`，保存在对应 `win30/<stage>` 及 `win144/<stage>`；`scope` 的 `--legacy` 输入取各档 `unclaimed/unclaimed/commit-0000000000000003.bin.gz`。以 `--stage compare` 对归档根做全轨迹逐字节比较。执行器的必填选项还包括 `--old-project`、`--project`、`--godot`、`--out`。每项在独立临时 APPDATA、LOCALAPPDATA 和槽目录中运行。[执行器](../../../../tools/p4_f_r01/storage_trials.py) · [真实驾驶与故障断言](../../../../tools/p4_f_r01/storage.gd)
