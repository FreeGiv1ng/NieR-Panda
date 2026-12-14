# IDEA-034 · 四区动态环境集中验收

> 本页为历史记录。执行旧版试玩或复测命令需另行检出[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。正常游玩请按[正式版说明](../../../README.md)启动。

2026-12-14 · P6 体验打磨 · [设计与状态表](../../ART_DIRECTION.md#idea-034) · [DEC-137](../../DECISIONS.md#dec-137) · [工程版本](https://github.com/FreeGiv1ng/NieR-Panda/commit/744434c3d9b71b33ef4f78e62338a35fc45ef1d3)

**[看 28.57 秒实机演示](four-sectors.mp4) · [查看历史试玩入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/PURGE-Playtest.cmd)**

视频从空槽实机路线按时间顺序截取 857 帧，30 fps，原速硬切。起始为 SCAN，4.00 秒起看 DATA 净化和 R3 混合弹幕，12.97 秒起看 R5 守护与结束，19.47 秒起看 B05 蓄力、锁定与发射，26.13 秒起看最终恢复。无音轨，未收录本机限定音乐。

**P6-P 验收通过。** 2026-12-14，用户确认已完成实际体验验收，ChatGPT 已对 [de5643cb4028788979093374baaf5c4e7cab9991](https://github.com/FreeGiv1ng/NieR-Panda/commit/de5643cb4028788979093374baaf5c4e7cab9991) 进行远程增量源码与证据复核，无新增阻塞项及必要修订项。按 [DEC-138](../../DECISIONS.md#dec-138) 补记。以下保留送验时的工程记录、素材与试玩方法。

## 一、同一时刻，左侧原 P6，右侧本次版本

每张 PNG 并列两幅 1920×1080 原始画面。点击原图可放大。两次均由相同的自动输入路线触发。左图采用 [144da623bba1644ea056186379c354ddc480d383](https://github.com/FreeGiv1ng/NieR-Panda/commit/144da623bba1644ea056186379c354ddc480d383) 的正式运行文件。

### 01　SCAN　·　T2

观察表盘对称性与指针反转。场内橙色环弹应始终先于场外刻度被看见。

[![T2 原工程与对称扫描盘](scan.png)](scan.png)

### 02　DATA　·　R3

文件层错位，侧边通道传输数据。观察两侧碎块会不会干扰识别场内混合弹幕、锚点和惯性地面。

[![R3 原工程与受污染文件叠](data.png)](data.png)

### 03　PROCESS　·　R5

左侧六排成对运转，东侧以桥下总线连接支线。供能区、节点与两道门使用原来的场内表现。

[![R5 原工程与并行阵列](process.png)](process.png)

### 04　CORE　·　B05 锁定

观察断环向场心收拢时，三条锁定带及两类地面是否依然清楚。断环与碎块只在场外低层移动。

[![B05 原工程与失稳环带](core.png)](core.png)

## 二、本次版本内的状态对照

| 画面 | 左 → 右 | 观察依据 |
| --- | --- | --- |
| [DATA 净化](clean.png) | R1 污染 → 完成后向出口移动 | 实机路线。片层回正、碎块没入、侧条转绿。相机随角色按原规则移动。 |
| [PROCESS 受损](guard.png) | 6/6 → 3/6 | 独立房间固定时间，测试脚本设置任务完整度，观察下三排沉降和熄灯。整线实战节点保持 6/6，录像覆盖守护结束。 |
| [CORE 恢复](restore.png) | 胜利第 10 → 121 帧 | 实机路线。实际根净化和胜利锁定在先，断环随原有解体演出平复，随后进入原网络与报告。 |

[状态采样](pairs.json)中 `readings` 的每项为帧号及五个值，依次为净化面积比例、成功过渡、守护完整度比例、驱动量、胜利恢复。前两项和恢复量按 0.05 取整，空值表示该房未写入此参数。R3 完成后仍可保留未净化格。HUD 按原锚点计分。R3 旧连锁粒子问题仍见[此前复现](../p6/PLAY_REVIEW.md)。

## 三、试玩与迭代

在本地 Windows 工程根目录打开 [PURGE-Playtest.cmd](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/PURGE-Playtest.cmd)。需要 Godot 4.7.2，首次可能先无界面导入。每次生成独立试档。用原软件入口操作，不覆盖正式存档。

| 选择 | 软件入口 | 起点 |
| --- | --- | --- |
| 1 | 开始新游戏 | SCAN 教学 |
| 2 | 继续游戏 | CP-01，经 P-01 进入 DATA |
| 3 | 继续游戏 | CP-02，经 P-02 进入 PROCESS，R5 清场后可向东 |
| 4 | 继续游戏 | CP-BOSS，经 ACCESS 进入 CORE 战斗 |
| 5 | 查看查杀报告 | 完成档，仅复看报告 |

迭代优先用[直载工具](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6_env/preview.gd)。在工程外指定独立的 `$out`、引擎绝对路径 `$godot`。脚本不读正式存档。图形命令末尾可将 `R5` 换成其他房间编号，省略则出七处检查图。

```powershell
$env:APPDATA = $out
$env:LOCALAPPDATA = $out
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/p6_env/preview.gd
& $godot --path . --position 6000,4000 --resolution 1920x1080 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://tools/p6_env/preview.gd -- "$out/direct" R5
```

## 四、工程核验

- [独立克隆资源清单](assets.json)核对工程提交 `744434c3d9b71b33ef4f78e62338a35fc45ef1d3` 的 267 个文件，Godot 加载 147 项，无失败。首次导入后工作树干净。独立副本再次运行 [bake.gd](../../../tools/p6_env/bake.gd)，11 个压缩网格共 669,825 字节，逐件 SHA-256 相同。原创几何、字形与[顶点动画](../../../assets/sector/relief.gdshader)，无新外部素材、音源或使用许可。场景每房一个专用表面，未添加逐块脚本、实时灯光、碰撞体或额外视口。
- [回归摘要](regression.json)含 7 处直载 58 项检查、5 个试玩参数启动、P6 原 26 例 2,728 项断言。直载检查覆盖时钟停顿、局部净化、回染、守护、阶段和直接恢复终点。图形直载另含 11 次写图检查。既有用例全通过，按用例逐项比对名称与布尔结果，和 [P6 原逐条清单](../p6/checks.json)一致。包括全存重试、跳点、低血和 24 次战前点恢复。
- [前后抽样](pairs.json)两轮各 15,091 步、154 项检查、76 个流程事件，106 对采样字段一致。`fields` 为绘制帧、驱动步、逻辑时间、相机变换、FOV、角色位置、HP、弹数和感染版本。两个完成档散列相同。另比对 62 对战斗 PNG 的矩形 [520,1400) × [140,810)。55 对完全一致，7 对教学画面的差异只在 x≤553 或 x≥1366 的边缘。四张主图另取 [560,1360) × [160,900)，仅 SCAN 最下方 4 行有差异。抽样不能代替实际操作和注意力判断。
- 实机回放使用 [capture.gd](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6_env/capture.gd) 和 `all-retry`。旧工程仅放入采集脚本，未装入新资产或运行代码。新工程额外指定 `movie`。固定 60 Hz、静音、每隔一帧读取录像片段。PNG 无损并列，短片由 FFmpeg 编为 H.264 720p。录像不作性能依据。

## 五、默认实窗性能

[原门槛与附加限帧历史](../p6/PERFORMANCE.md)按 [DEC-136](../../DECISIONS.md#dec-136) 保留。D02 同机，Windows x64，i7-14650HX、RTX 5060 Laptop，Godot 4.7.2，Vulkan Forward+，1920×1080，4×MSAA，VSync 开，143.912 Hz，默认引擎上限 0，物理 60 Hz。WASAPI 48 kHz，四区环境音、正式音效、本机已登记三首试听。两轮均从空槽走六格全存、R6 战败重试、三阶段、自然胜利至返回软件，15,091 步、165 项通过，完成档逐字节相同。

| 本机实测 | 绘制间隔 | 秒 | 平均 FPS | P95 ms | P99 ms | 最大 ms | 超过 25 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [改前](before.json) · [原始 CSV](before.csv.gz) | 37,624 | 262.661 | 143.24 | 9.645 | 10.476 | 376.667 | 14 |
| [改后](after.json) · [原始 CSV](after.csv.gz) | 37,667 | 262.667 | 143.40 | 9.434 | 10.277 | 383.764 | 11 |

**改后达到稳定 60 FPS、P95 ≤16.67 ms、P99 ≤25 ms 的默认运行要求。** 最长间隔为 T1 首次活动绘制。R1、ACCESS 重组各有约 152 ms，Boss 战最大 47.034 ms，B05 段最大 10.574 ms。未剔除长帧。两轮均有窗口焦点事件，绘制序号无缺口。前测使用 P6 原窗口，后测用[后台入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6_env/background.gd)在首个采样前将等尺寸窗口移到屏幕外，保留引擎和音频设置。测量对象为 `frame_post_draw` 间隔。位置、系统调度和缓存会影响单轮数字，差值不足以证明提速。附加限 60 组沿用历史未达标记录，本轮未重测。

### 集成复核命令

使用全新输出目录，三个步骤串行。跟随 [P6 复现说明](../p6/REPRODUCE.md) 准备本机有权使用的 `$manifest`。无清单时移除 `music $manifest` 两项并单记缺轨负载。正式计时不设固定帧率，不读回画面。

```powershell
python -X utf8 tools/p6/regress.py $godot . "$out/checks" --workers 3
$d = "$out/film".Replace('\','/')
New-Item -ItemType Directory $d
& $godot --path . --position 6000,4000 --rendering-driver vulkan --rendering-method forward_plus --resolution 1920x1080 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://tools/p6_env/capture.gd -- $d "$d/slot" readback all-retry movie
$d = "$out/perf".Replace('\','/')
New-Item -ItemType Directory $d
& $godot --path . --position 6000,4000 --rendering-driver vulkan --rendering-method forward_plus --resolution 1920x1080 --script res://tools/p6_env/background.gd -- $d "$d/slot" formal all-retry music $manifest
python tools/p6/timing.py "$d/intervals.csv"
```
