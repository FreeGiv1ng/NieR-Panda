# P3-B 移动、瞄准与空间交互

2026-12-06，Godot 4.7.2 Stable，Windows x64。正式入口为可操作的 R1（M）。P3B-01～15 的适用工程检查已执行，P3B-12 的普通应用切换通过，特殊工具窗的前台与输入捕获差异仍然开放。用户集中操作、其他 DPI 与 ChatGPT 固定提交独立复审待验。[工程接口](../../GAME_ARCHITECTURE.md) · [实窗渲染帧](native/attempt-08/room.png)

开工时本地 HEAD、origin/main、Git 协议查询及 GitHub 连接器均指向 `4ba2b0d0e10300c31fa879be8163696eef6f0621`，是本批唯一父提交。其父为 `d65655f856e89d31576acc381b2b3650bdf86ca9`。已有协作说明和私有编辑器插件开关保留在本地。本次将 P3-A 裁定、B-I～III 的实现、测试与归档合入一个工程提交。以 `git log -1 --diff-filter=A --format="%H %P" -- docs/evidence/p3-b/README.md` 可在正式 main 定位本批及其父提交。[P3-A 固定版本](https://github.com/FreeGiv1ng/NieR-Panda/commit/4ba2b0d0e10300c31fa879be8163696eef6f0621) · [复审补记](../p3-a/README.md)

## P3-C 开工时补记的最终结论

用户与 ChatGPT 接受固定提交 `321e1af0229af131fd139bfe54d5dc6c3fb169f4`，唯一父提交 `4ba2b0d0e10300c31fa879be8163696eef6f0621`。P3B-01～15 在各自范围内独立复审通过，零技术阻塞项、零必要修订项。四份 2,747 步运动 CSV 及 Git blob 一致，双档各 197 项断言通过。20/120 格/s、三个偏航角的六组薄墙接触，以及四份 CSV 的 6,630 个帧间隔经独立复算，十二轮有限回收证据成立。P3B-11 限当前 DPI 及已测窗口，P3B-12 普通 Alt+Tab 通过，特殊工具窗捕获异常继续开放。复审未重跑 Windows Godot、逐件复算全部源码散列或复算全部历史失败轨迹。[受审提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/321e1af0229af131fd139bfe54d5dc6c3fb169f4)

用户实际试玩六项通过，包括正常移动、急停和斜移，连续反向，移动与准星独立，贴墙、压角及脱离，四房操作尺度，以及黑边、Alt+Tab 与窗口恢复。补充意见为无，保留 B 档。用户接受该版本、无需 P3-B-R1，并授权 P3-C 主体及 D03 候选连续实施与快进交付。

## 操作入口

在编辑器按 **F5** 进入正式 R1，WASD 移动，鼠标瞄准。准星表示当前投影有效。可在编辑器打开独立四房场景后按 **F6**，或在工程根用 Godot 直接启动该场景。按 **1/2/3/4** 分别重新进入 S（T1）、M（R1）、L（R3）、XL（B），**F11** 切全屏。房型和按键提示在独立窗口标题中。要体验原生留边、Alt+Tab 和全屏，请使用独立游戏窗口。[四房场景](../../../tools/p3_b/room_review.tscn)

```powershell
& $Godot --path . res://tools/p3_b/room_review.tscn
```

一轮体验可依次检查斜移与急停、连续反向、向移动反方向瞄准、沿四面墙经过门格与墙角，再切换四房观察尺度。把窗口改至 4:3，把指针从黑边移回内容区；按住方向键切换应用，在外部松开后返回检查是否静止。B 档和 0.43 格移动半径均保留调校余地。

## 验收矩阵

| 编号 | 实际结果 | 原始记录或检查入口 |
| --- | --- | --- |
| P3B-01 | 三处基线一致，公开索引干净导入。无场景覆盖启动默认 R1，1152×648 原生客户区收到 WM_CLOSE，退出 0。录制八帧，保留末帧。 | [导入](checks/clean-import.log)、[启动与退出码](bench/run.json)、[F5 实帧](bench/entry-render.png) |
| P3B-02 | 56 个 P2 资产同路径同 blob。活动玩家的子模型完整实例化原包装，地面根点及 Center、Forward、Muzzle 通过九房检查。球形移动体独立，墙体可阻挡。 | [九房及包装](checks/world.json)、[索引核查](verification.json)、[玩家场景](../../../scenes/player/cleaner.tscn) |
| P3B-03 | 八个输入方向均归一化。每向从静止按住 12 步，斜向与轴向合速度均为 7.5 格/s。W+D、A+D 的按松组合另经 Godot 键事件验证。 | [逐步轨迹](checks/motion/30/trace.csv)、[引擎事件](checks/room-review.log) |
| P3B-04 | 八方向逐步符合加速 48、松键减速 56。满速连续反向的速度逐步过零，再到反向上限。 | [逐项断言](checks/motion/30/results.json) |
| P3B-05 | 固定世界目标，玩家向右移动 35 步。每步即时方向由移动后的真实位置决定，朝左瞄准时仍能向右达到满速。 | [逐步 XZ、实速与瞄准](checks/motion/144/trace.csv) |
| P3B-06 | 四种机位各取八个环向目标。独立解析透视给出预期逻辑像素，正式 Camera3D 求地面交点。中心重合、无穷坐标、无正向交点、留边及窗外均保留上次方向，合法输入可恢复。 | [预期、交点与向量](checks/motion/144/results.json)、[独立公式](../../../tools/p3_b/motion.gd) |
| P3B-07 | 新目标在本步改变逻辑朝向，模型以 12 rad/s 跟随。四房均观测到仍有夹角时逻辑方向已到位。实际准星沿用 P2-B 的深色主体和浅边断开十字。 | [表现与逻辑方向样本](checks/motion/30/results.json)、[实帧](native/attempt-08/room.png) |
| P3B-08 | 九房逐格验证墙、门类别、完整方块的物理覆盖及相机，共 3,276 条世界断言。四个代表房从出生点连续抵达关闭门禁。P2 查看器仍使用纯视觉房间。 | [世界结果](checks/world.json)、[墙段与显示格对应检查](../../../tools/p3_a/check_world.gd) |
| P3B-09 | 四房斜入射跨门墙接缝、持续压角后反向脱离。R1 连续经过四角且始终处于合法半径内缩界。西北角脱离首步 X/Z 实速均约 0.56568 格/s，第 22 步合速 7.5。 | [接触点、法线和速度](checks/motion/30/results.json)、[修正前后](motion/README.md) |
| P3B-10 | 真实连续运动接触 8×1×0.05 格薄墙，墙偏航 0°、25°、−40°，20/120 格/s 各三次。第一自由步分别为 0.33333349、2.00000000 格。六次均停在近面，球心到箱中心面的最小法向距离约 0.456 格。 | [压力几何与原始行程](checks/motion/144/results.json) |
| P3B-11 | 125% DPI 的普通、4:3、超宽、全屏及恢复实窗均有原生客户区、引擎事件和世界坐标。26 个有效样点相对独立公式最大误差 0.02139 格，3 个黑边样点保留方向并拒绝点击。 | [布局、像素及焦点矩阵](native/README.md)、[88 个带时标样本](native/attempt-08/run.json) |
| P3B-12 | Win32 SendInput 按住 D 和左键，以 Alt+Tab 切至另一进程后，速度、方向和左键资格清零。窗外松键后返回位置不变，新按有效。程序化激活特殊工具窗曾保留游戏线程焦点与捕获并继续移动，列 PV-RISK-009。 | [07 特殊窗](native/attempt-07/run.json)、[08 普通 Alt+Tab](native/attempt-08/run.json)、[MCP 独立注入](mcp-final.json) |
| P3B-13 | 30/144 模拟显示帧率分别经过 1,373/6,593 个显示帧，各 2,747 个真实物理步、197 条断言。两档完整轨迹逐字节相同，工作树与独立干净索引复跑结果也相同。 | [双帧率及容差](checks/motion/comparison.json)、[四份轨迹比对](verification.json) |
| P3B-14 | 两档会话回归各 23 条断言、12 次重置、51 个有序事件。旧玩家、房间与会话弱引用按期失效。真实窗口中持键重置后仍在出生点。P2-B～F 的 14 个关联检查通过。 | [会话轨迹](checks/logic-30.json)、[原生重置](native/attempt-08/run.json)、[前序命令与退出码](checks/checks.json) |
| P3B-15 | 正式入口、独立四房入口、窗口实帧与有限性能取证齐备。综合套件 21 个进程（8 headless、13 Vulkan）均退出 0，另跑了两档运动回放。全部 326 个索引源文件前后散列一致。 | [操作入口断言](checks/room-review.log)、[综合检查](checks/checks.json)、[逐件散列](checks/source-sha256.json) |

## 性能与有限回收

D02，RTX 5060 Laptop，Godot Forward+ Vulkan，1920×1080、4× MSAA、60 Hz 物理步，屏幕约 143.91 Hz。沿用 P3-A 的采法，各静态负载预热至少 3 秒再采 15 秒。每组 2,159 个间隔，均无超过 16.67 ms 的记录；首次 M 房创建至首绘 111.592 ms，单独计时。以下百分位采用升序最近秩。[运行设置及逐轮计数](bench/probe.json) · [复算](verification.json)

| 负载 | 间隔数 | 平均 FPS | P95 / P99（ms） |
| --- | ---: | ---: | ---: |
| 空视口 | 2,159 | 143.90 | 10.384 / 11.498 |
| M 驻场 | 2,159 | 143.91 | 10.064 / 11.692 |
| XL 驻场 | 2,159 | 143.90 | 10.340 / 11.597 |
| M 原生持键横移，独立短样本 | 153 | 143.91 | 8.293 / 11.949 |

M/XL 交替重建 12 轮，释放后均为 1 个节点、0 个孤儿，暖态资源为 36（P3-A 为 32）。第 1 至第 12 轮的引擎静态内存增加 41,316 字节，其中包含测试端保留的逐轮记录。PV-RISK-011 的长期回收及正式战斗负载仍待 P6-C。[空载](bench/empty.csv) · [M](bench/M.csv) · [XL](bench/XL.csv) · [横移](native/attempt-08/frames.csv) · [P3-A 对照](../p3-a/bench/README.md)

## 失败、输入来源与后续边界

- 运动前五轮保留两种帧率的完整位置、实速和接触记录。先修正压角残速，再合并同类墙段；由实际扫掠接触点与法向计算触面比例后，通过既定跨帧率容差。[六轮演变](motion/README.md)
- 原生窗口前七轮记录包括探针文件交换竞争、全屏两行高度差、虚拟键与扫描码差异、工具窗留下的输入捕获。普通 Alt+Tab 成功与程序化工具窗异常各自有 Windows 线程观测。默认窗口的 Win32 截图仍返回灰图，有效入口图取自另行启动相同默认入口的 Godot 录帧。[实窗失败](native/README.md) · [原灰图](bench/entry-win32.png) · [有效入口图](bench/entry-render.png)
- 早期 UID 准备副本曾有编辑器安全写入提示；首次四房冒烟启动还曾在标准错误报告相对日志目录创建问题。保留当次可取得的引擎日志，后续用独立用户目录及绝对日志路径。最终新建的公开索引副本导入与诊断均通过。[UID 导入](setup/uid-import.log) · [早期冒烟](setup/review-smoke.log) · [正式导入](checks/clean-import.log)
- Win32 SendInput 经过 Windows 原生输入队列。Godot MCP 在独立 headless 实例注入 D、逻辑指针和左键，可见位置变化及资格按下/释放；MCP 的主动停止记录独立于默认入口的 WM_CLOSE。Godot 动作注入（`ui_right`、`ui_accept`）与物理键事件分别检查；仅物理 WASD 键事件进入正式适配层。数学样点与显式回放均不能替代物理鼠标的用户验收。[开发期 MCP](mcp-headless.json) · [最终 MCP](mcp-final.json) · [引擎事件检查](checks/room-review.log)
- 当前仅一块 120 DPI 显示器。其他 DPI、四房手感、近墙遮挡、Boss 后方的合法路径与实际战斗危险继续跟踪 PV-RISK-007/008/009。PANDA CORE 的 1.50 格仅作历史诊断。P3-C 可读取位置、实速、输入、即时方向及左键资格；PV-RISK-010 的弹丸连续碰撞与 D03 判定留给 P3-C。D04～D05 保留原责任，P3-C 待授权。[架构与接口](../../GAME_ARCHITECTURE.md) · [路线与风险](../../ROADMAP.md)

## 工程复现

在干净 Git 检出根目录执行，各输出目录使用新名称。将 `$Godot` 和 `$GodotGui` 分别设为 Godot 4.7.2 Windows x64 控制台版和窗口版可执行文件。三个命令依次运行，使原生窗口和基准独占 GPU。

```powershell
python tools/p3_a/verify.py --godot $Godot --out build/p3b-verify
python tools/p3_b/native_run.py --godot $GodotGui --out build/p3b-native
python tools/p3_a/bench.py --godot $GodotGui --output build/p3b-bench
```
