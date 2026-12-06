# 公开副本的三项独立技术复跑

2026-12-06，Godot 4.7.2 Stable Windows x64。在最终公开工程副本完成干净导入后，分别启动三个 headless 引擎进程。每个进程使用独立 APPDATA、60 Hz 逻辑和全新输出目录。运行前核对 GameSession、CombatWorld、五份敌人脚本与三份验收脚本，公开副本与工作树的 Git blob 十项一致。这里使用程序化初态；六组实际输入回放与用户手感验收另行记录。

| 专项与范围 | 本轮结果 | 完整观测 |
| --- | --- | --- |
| A01～06、A10 表现、A11。真实模型、运动、发射、部位与守护接口 | 279/279，引擎退出码 0 | [断言](actors/checks.json) · [实际战斗事件](actors/events.jsonl) · [引擎日志](actors/engine.log) |
| A07～10。部署资格、预约、预算、目标与保护 | 106/106，引擎退出码 0 | [断言](deployment/deployment-results.json) · [战斗与部署事件](deployment/deployment-events.jsonl) · [引擎日志](deployment/engine.log) |
| A12，含 CP-01 恢复后实际重建保护。发射、激活、死亡、任务与脉冲边界 | 101/101，引擎退出码 0 | [断言与事件](boundaries/boundaries.json) · [引擎日志](boundaries/engine.log) |

三进程合计执行 486 项断言。对照原工作树最后一轮，用 SHA-256 核对五份数据文件，两项敌人结果、两项部署结果与一项时序结果皆逐字节一致。对照物依次为 [敌人专项](../actors/final/)、[部署专项](../deployment/run-04/) 和 [时序第 05 轮](history/p4-a12-05.json)。重复执行不增加需求数。

## A12 开发记录

| 轮次 | 观察与调整 |
| --- | --- |
| [01](history/p4-a12-01.log) | 两处由 Variant 推断变量类型时触发警告作为错误；脚本未装载，此轮仅有日志。 |
| [02 日志](history/p4-a12-02.log) · [事件与断言](history/p4-a12-02.json) | 78 项中 5 项未满足。击杀白弹实际与刚发射的 Y 抵消，预期致死及残弹检查的前提不成立。 |
| [03 日志](history/p4-a12-03.log) · [事件与断言](history/p4-a12-03.json) | 用 N 发射配置分离消弹与致死边界，78/78。Y 的真实同刻抵消在后续专项独立覆盖。 |
| [04 日志](history/p4-a12-04.log) · [事件与断言](history/p4-a12-04.json) | 扩项至 93/93，包括真实隔离 CP-01 写盘、恢复与新代保护。 |
| [05 日志](history/p4-a12-05.log) · [事件与断言](history/p4-a12-05.json) | 扩项至 101/101，涵盖零延迟新生发射者的出生致死，以及存活发射者的同刻 Y 一对一抵消。 |

## 复现

从已干净导入的工程运行。前两个脚本参数为已建立的独立输出目录，第三个参数为全新构建测试目录里的 JSON 文件绝对路径。第三个脚本在其同级创建本轮 CP-01 单槽并经 RunRecovery 读回。归档中的 A12 JSON 包含全部观察，二进制检查点保留在隔离构建目录中。每次运行前将 APPDATA 指向独立测试目录。

```powershell
& $godot --headless --fixed-fps 60 --path $project --script res://tools/p4_a/actor_checks.gd -- $actorDir
& $godot --headless --fixed-fps 60 --path $project --script res://tools/p4_a/deployment_checks.gd -- $deploymentDir
& $godot --headless --fixed-fps 60 --path $project --script res://tools/p4_a/boundaries.gd -- $newBoundaryJson
```
