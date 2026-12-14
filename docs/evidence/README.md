# NieR:Panda 验收与复审索引

**v1.0.0 已于 2026-12-14 正式发布，P0～P7 已结项。** [下载与运行](../../README.md) · [发布与附件校验](p7/RELEASE.md) · [项目报告](../PROJECT_REPORT.md) · [阶段结论](../ROADMAP.md)

查当前规则请从 [GDD](../GDD.md) 和[决策记录](../DECISIONS.md)进入。下列材料按验收当时的版本保留。“待授权”“待复审”、旧 F5 入口和试玩指令只适用于对应批次。用户实玩、工程自测和独立复审分别记载，不能相互替代。

## 正式版与已知边界

| 需要核对的内容 | 证据 |
| --- | --- |
| P7 原始发行包、构建输入、复测方法 | [候选验证与实测范围](p7/README.md) · [包内清单](p7/package.json) · [正式结项](p7/RELEASE.md) |
| P6 默认性能与附加限帧偏差 | [阶段报告](p6/ARCHIVE.md) · [实测与长帧](p6/PERFORMANCE.md) · [复现方法](p6/REPRODUCE.md) · [DEC-136](../DECISIONS.md#dec-136) |
| P6 资源恢复与 IDEA-034 | [干净克隆与历史恢复](p6/RESOURCES.md) · [四区环境演示与实测](p6-env/README.md) |
| P5 软件、操作提示、剧情与视听 | [最终归档](p5/ARCHIVE.md) · [第一波验收](p5-wave1/FINAL.md) · [第二波回归](p5-wave2/README.md) |
| 公开版素材范围 | [视觉与字体](p5-wave1/RESOURCES.md) · [声音与许可](p5-wave2/RESOURCES.md) · [DEC-139](../DECISIONS.md#dec-139) |

P6 默认运行达标，附加限 60 的 P95 为 17.264 ms，未达原门槛，用户接受该偏差。课程试听记录不扩展公开发行权限。正式包保留 36 项原创声音，背景音乐静默。

## P4 房间、Boss 与整线

下表的试玩单用于复核当时的操作条件。查看当前玩家操作请读[发行说明](../../README.md)。同一场景的试跑、修订与正式结果按轮次对照，失败样本保留在原目录。

| 批次 | 历史试玩与用户实测 | 复审、修订与最终结论 |
| --- | --- | --- |
| A 敌人部署与同刻结算 | [R02 用户实测](p4-a-r02/USER_REVIEW.md) | [修前与修后](p4-a-r02/boundaries/README.md) · [复审](p4-a-r02/review.md) · [归档](p4-a/ARCHIVE.md) |
| B 教学与首区 | [试玩](p4-b/PLAYTEST.md) · [实测](p4-b/USER_REVIEW.md) · [R01 试玩](p4-b-r01/PLAYTEST.md) · [R01 实测](p4-b-r01/USER_REVIEW.md) | [主体复审](p4-b/review.md) · [R01 复审](p4-b-r01/review.md) · [归档](p4-b/ARCHIVE.md) |
| C 感染网络 | [试玩](p4-c/PLAYTEST.md) · [实测](p4-c/USER_REVIEW.md) | [试跑](p4-c/attempts/README.md) · [复审](p4-c/review.md) · [归档](p4-c/ARCHIVE.md) |
| D 复制源与敌群 | [试玩](p4-d/PLAYTEST.md) · [实测](p4-d/USER_REVIEW.md) | [试跑](p4-d/attempts/README.md) · [复审](p4-d/review.md) · [归档](p4-d/ARCHIVE.md) |
| E 守护战 | [试玩](p4-e/PLAYTEST.md) · [实测](p4-e/USER_REVIEW.md) | [试跑](p4-e/attempts/README.md) · [复审](p4-e/review.md) · [归档](p4-e/ARCHIVE.md) |
| F 容量支线与 R6 | [试玩](p4-f/PLAYTEST.md) · [R01 试玩](p4-f-r01/PLAYTEST.md) | [首次试跑](p4-f/attempts/README.md) · [R01 试跑](p4-f-r01/attempts/README.md) · [正式路线对照](p4-f-r01/routes/README.md) · [归档](p4-f/ARCHIVE.md) |
| G 三阶段终战 | [试玩](p4-g/PLAYTEST.md) · [R01 试玩](p4-g-r01/PLAYTEST.md) | [试跑与反例](p4-g/attempts/README.md) · [取舍](p4-g/DECISION_REVIEW.md) · [R01 试跑](p4-g-r01/attempts/README.md) · [归档](p4-g/ARCHIVE.md) |
| H 整线与完成档 | [整线试玩](p4-h/PLAYTEST.md) | [试跑](p4-h/attempts/README.md) · [整线结果与用户合并验收](p4-h/README.md) |

用户合并验收了 G-R01、G-Final 和 H，免除这三个提交的额外独立复审。早先的独立复审仍有效。Boss 影像可对照[初样](p4-g/attempts/window/media01/window.json)、[主体实窗](p4-g/window/README.md)和 [R01 实窗](p4-g-r01/window/README.md)。

## P3 核心玩法与复审

[阶段总表](p3/README.md) · [C-Final 与 D 复审补记](p3-e/prior.md) · [E 复审及试玩补记](p3-f/prior.md) · [FG 最终复审与用户裁决](p3-final/review.md)

| 专项 | 原始材料 |
| --- | --- |
| C 碰撞与 D03 | [首次几何对照](p3-c/geometry/README.md) · [见证点修订](p3-c-final/geometry/witness-development/README.md) · [最终回归](p3-c-final/regression/README.md) |
| D 能量与擦弹 | [综合负载](p3-d/bench/README.md) · [接触判定](p3-d/contacts/README.md) · [擦弹 CPU 对照](p3-d/contacts/cost/README.md) · [原生窗口](p3-d/native/README.md) · [资源账本与会话](p3-d/session/README.md) |
| E 感染与守护 | [网格与遮挡](p3-e/grid/README.md) · [专项回放](p3-e/trials/README.md) · [回归](p3-e/regression/README.md) |
| F 存档与恢复 | [单槽协议](p3-f/store/README.md) · [公开输入与前序回归](p3-f/regression/README.md) |

查看 D03 逐帧接触对照，可分别下载[首轮页面](p3-c/final/geometry/review.html)或[修订版页面](p3-c-final/regression/suite/geometry/review.html)后在浏览器打开。各轮的 HTML 与轨迹按原试验目录保留，便于核对生成结果。不同帧率的轨迹即使逐字节一致，也各自记录该轮运行结果。

## P0～P2 原型与视觉验收

[环境验收](P0-验收摘要.md) · [P1.V 独立玩法原型与关卡交接](../PROTOTYPE_REPORT.md) · [P2 阶段总表](p2/ARCHIVE.md)

| 批次 | 首轮材料及后续验收 |
| --- | --- |
| A 制作流程 | [模型交换与复现](p2-a/ARCHIVE.md) |
| B～D 环境、模型与特效 | [环境](p2-b/FIRST_LOOK.md) · [模型](p2-c/FIRST_LOOK.md) · [特效](p2-d/FIRST_LOOK.md) |
| E 四型房与场内表现 | [房型](p2-e/rooms/FIRST_LOOK.md) · [混合弹幕修订](p2-e/r1/mixed/README.md) · [Boss](p2-e/boss/FIRST_LOOK.md) · [感染](p2-e/infection/FIRST_LOOK.md) · [功能](p2-e/functions/FIRST_LOOK.md) · [合成](p2-e/composition/FIRST_LOOK.md) · [阶段验收](p2-e/PHASE_REVIEW.md) |
| F 综合验证 | [首轮](p2-f/FIRST_LOOK.md) · [输入](p2-f/input/FIRST_LOOK.md) · [音频](p2-f/audio/FIRST_LOOK.md) · [用户验收](p2-f/USER_REVIEW.md) · [风险复验](p2-f/RVT.md) |
