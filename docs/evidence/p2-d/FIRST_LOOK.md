# P2-D 首轮艺术验收 · 几何动态特效

2026-12-05。**请先全屏播放 [28.6 秒验收短片](motion/review.mp4)。** 开场是两个黑色敌人的先后瓦解。第 4 段是原速闪避，第 5 段是同一次横移的四分之一速诊断。第 9 段是死亡，第 10 段把闪避、瓦解、传输、消弹与 R2 实弹放回同一画面。用户实际艺术验收待进行，当前成果仅本地。

## 分段观看

| 短片起点 | 单段实拍 | 在画面中观察 |
| --- | --- | --- |
| 0.00 s | [敌人瓦解](motion/enemy.mp4) | 中央的长方体和圆柱先后失效，黑灰块外散，原模型上形成方格孔洞。 |
| 1.52 s | [抵消、墙击、N 穿越](motion/impacts.mp4) | 中央偏左先出现白橙抵消，随后看最右墙内沿的灰白碎片，最后看中央稍下的白弹与紫弹交错后继续飞行。 |
| 3.82 s | [远侧门禁](motion/gate.mp4) | 上沿中央三格同步开路，红纹残片短暂存在，两侧白墙连续。 |
| 5.08 s | [CLEANER 原速闪避](motion/dash.mp4) | 中央偏左向右横移。从第一帧位移起计 180 ms，观察高速段能否一直认出机首和当前位置。 |
| 6.15 s | [¼× 位置诊断](motion/dash-slow.mp4) · [分阶段原像素对照](dash-phases.png) | 诊断圈跟随地面参考根。核心锚点比地面高 0.12 格，在俯视透视下两者有少量纵向像素差。 |
| 10.37 s | [安全生成重组](motion/spawn.mp4) | 地面括号、碎片汇聚和保留缺块的圆柱指示预告，收到模拟激活事件才成为完整机体。 |
| 13.43 s | [三路传输](motion/transfer.mp4) | 从左侧黑球看向三个端点，其中一个目标移动、一个先消失。浅色流在地板上较细，适合按 1080p 原尺寸看方向。 |
| 15.80 s | [区域离场与抵达](motion/region.mp4) | 左下抽离、空场等待、右上聚合。模拟切换和就绪事件分别放行两个阶段。 |
| 18.67 s | [CLEANER 专属死亡](motion/death.mp4) | 中央机体失稳，翼壳与内构分离，黑白碎片向外散，死亡点持续为空。 |
| 20.58 s | [综合原速](motion/combined.mp4) · [1080p 并发帧](combined.png) | 同时看玩家核心、三色实弹、可穿过的间隙和 N04-S 黑体白锥。右侧灰白墙击很短。 |
| 22.90 s 起 | [前进](motion/forward.mp4) · [斜移](motion/diagonal.mp4) · [朝向独立](motion/strafe.mp4) · [近墙截断](motion/wall.mp4) · [连续两次](motion/repeat.mp4) | 近墙段在右下方。连续试验的第二次移动从上次终点开始。 |

每段均取自 Godot 的 1920×1080、4× MSAA SubViewport，使用已验收的 21×17 M 房、+Z 侧 68° 透视、镜距 36、垂直 FOV 34.5°、目标 (0,0,1.9)，保留 R2 原材质、全高墙、灯光及 HUD。测试时钟按 60 Hz 逐帧取样。原速每帧跨 16.67 ms，¼× 每帧跨 4.17 ms，180 ms 终点落在两个原速样本之间。离线采集确保每个预定样本有对应图像。15 段共 1,715 帧，每段和合辑均已完整解码核对数量。MP4 使用 H.264、YUV 4:2:0 有损编码，合辑左上另加段名，拼接时间有毫秒级舍入。像素检查采用编码前的 PNG。播放器显示帧率受设备影响。[采样清单](motion/index.json) · [解码核对](motion/decoded.json)

## 事件参数与技术结果

| 试件 | 实际参数与观察 |
| --- | --- |
| Dissolve | 普通死亡 0.38 s，标准 32 片、基础 14 片。模拟失效当帧开始消隐。抵消 0.16 s、7/4 片，墙击 0.12 s、5/3 片。N 穿越的碎片数为零。门禁解除当帧隐藏三格原件，副本直接从 57% 消隐起步，在 0.30 s 内瓦解，每格 12/6 片。 |
| Extract / Reconstruct · 闪避 | 20 格/s，0.18 s，通常 3.60 格。前 36 ms 抽离，中间 108 ms 数据流，末 36 ms 重组。三段共享连续移动时钟。六个原分件采用局部遮罩，双层核心挂在原 Center 上。标准 44 片、基础 20 片，尾端取最近 66 ms 的实际轨迹。六条轨迹各采 10 个时点，核心地面投影与独立预期位置最大差为 0。近墙从 z=6.80 到 7.98，实移 1.18 格。100 次结束或中途重置后，六件的姿态、可见性、原材质引用和临时子节点数均恢复。[位置与回收](cleaner-check.json) |
| Reconstruct · 生成 | 括号与模型共用实际目标。标准聚合窗口 0.78 s，预告结束前保留至少 28% 消隐。标准演示在场景时钟 0.45 s 发预告，1.60 s 模拟激活。另验移位、延后激活、取消及新一轮生成。 |
| Transfer | 每对端点每波 0.63 s，按当帧真实端点计算位置。三路分批启发，两波间隔 0.80 s；标准每路 8 片、基础 4 片。独立试件在 0.75 s 删除一目标、1.65 s 删除源，分别停止对应传输。[事件检查](event-check.json) |
| Extract / Reconstruct · 区域 | 离场用 0.45 s，上升流末端距中心最高 1.14 格，抵达用 0.55 s 聚合。演示时钟 0.45 s 离场、1.32 s 切换至 (3.5,0,−2)、2.20 s 就绪。专项另延后切换 2 s、延后就绪 3 s，控制标志只在就绪事件后恢复。 |
| CLEANER 死亡 · IDEA-025 | 模拟死亡立即失效，0.72 s 内真实六分件绕各自中心翻离，翼壳先消隐、内构稍后，标准两组各 22 片。重试、守护节点毁坏、单纯受伤、闪避结束四类输入均未触发。死亡后额外推进 4 s 仍为空场。原速第 72、114 帧的死亡点裁片与独立空场逐像素相同。[专项检查](cleaner-check.json) |

实墙对照在墙体内部放置抽离中段的核心与尾流，固定相机，逐像素比较显隐两幅画面。178×112 裁区在墙存在时差 0 像素，撤墙时差 863 像素。综合试件的独立峰值为 11 个活跃效果、配置 188 片、向渲染器提交 172 片。100 轮中半数自然结束、半数中途重置，稳定后树节点回到 139、MultiMesh 回到 0。初测发现演示在第二波传输结束前停住，观察窗口已延至 2.30 s，并重拍综合段。本轮技术自测修订发生在首次用户观看前。[遮挡与按键](display-check.json) · [资源、帧时间及复现](TECH_CHECKS.md)

## 运行与复现

在工程中打开 [P2-D 测试场景](../../../scenes/visual_tests/p2_d/inspection.tscn)，按 **F6**，或从项目根执行以下命令。`$godot` 指向 Godot 4.7.2 控制台程序。

~~~powershell
& $godot --path . --resolution 1920x1080 res://scenes/visual_tests/p2_d/inspection.tscn
~~~

| 操作 | 按键 |
| --- | --- |
| 单项与综合 | 1 敌人、2 抵消/墙击/N 穿越、3 门禁、4 闪避、5 生成、6 传输、7 死亡、8 综合、9 区域。Tab 返回综合。 |
| 时间 | 空格暂停/继续，英文句点每次推进 12 ms，S 切换 1×/¼×，L 切换循环。死亡终态保持，按 R 手动重置并重播。 |
| 对照 | R 从头播放；4 或 5 中按 N 切换六种运动或三种生成试验；V 开关真实位置诊断圈；B 切换基础/标准粒数并重播。当前选项显示在窗口标题。 |

重新采集请使用全新仓外输出目录。脚本可选传入片段名，仅重拍该段。编码使用已有 Python、Pillow 和 FFmpeg。

~~~powershell
$out = Join-Path ([IO.Path]::GetTempPath()) ("p2d-" + [guid]::NewGuid().ToString("N"))
$sceneDir = 'res://scenes/visual_tests/p2_d'
& $godot --path . --resolution 1920x1080 --disable-vsync --script "$sceneDir/capture.gd" -- "$out/frames"
& $python tools/p2_d/encode.py "$out/frames" "$out/motion" --ffmpeg $ffmpeg
& $python tools/p2_d/cleaner_frames.py "$out/frames" "$out/dash-phases.png"
& $godot --headless --path . --script "$sceneDir/check_cleaner.gd" -- "$out/cleaner.json"
& $godot --headless --path . --script "$sceneDir/check_events.gd"
& $godot --path . --resolution 1920x1080 --script "$sceneDir/check_display.gd" -- "$out/display.json"
~~~

## 来源、状态与接入责任

| 正式编号 | 本批资源与制作方法 | 证据及状态 |
| --- | --- | --- |
| AS-S01、WB-08 | [grid_mask.gdshader](../../../assets/effects/p2_d/grid_mask.gdshader) 与 [grid_mask.gd](../../../assets/effects/p2_d/grid_mask.gd)；项目编写的空间 Shader、逐实例进度和材质恢复，移动机体局部采样、固定门块世界采样。 | [局部/世界像素对照](shared-check.json)，Imported。 |
| AS-S08、FX-A | [chip.tres](../../../assets/effects/p2_d/chip.tres) 与 [fragments.gd](../../../assets/effects/p2_d/fragments.gd)；项目编写的原生 BoxMesh、哑光材质、MultiMesh，四种运动使用相同外部进度接口，可准确重采相位与截断端点。 | [标准/基础档及百轮检查](load-check.json)，Imported。 |
| FX-A、IDEA-025、AS-C01 | [CLEANER 试件](../../../scenes/visual_tests/p2_d/cleaner_demo.gd)；复用 P2-C 原 GLB 六分件，双层核心和诊断标记用 Godot 几何生成。 | [原速与慢放](motion/review.mp4)，Imported。 |
| FX-A、RVT-04 | [事件试件](../../../scenes/visual_tests/p2_d/event_demo.gd) 与 [展示驱动](../../../scenes/visual_tests/p2_d/inspection.gd)；模型、红纹和弹丸沿用 P2-B/C，新增括号、碎片调度与预设轨迹由项目生成。 | [综合与工程回归](regression.json)，Imported。 |

新增运行代码、几何和着色器均由本项目制作，画面为本工程实渲；FFmpeg、Pillow 只用于仓外证据加工。沿用 [P2-B 来源记录](../p2-b/ARCHIVE.md) 和 [P2-C 模型制作与权利记录](../p2-c/models/MODELS.md)。本批运行资源无需 Blender、MCP 或插件。原有本机配置差异、导入缓存、逐帧原图和未脱敏日志保留在本地。

P2-C 固定提交 `c41bb66a6e0f8cd96a4fdd1929f2f7704a72f324` 已通过 ChatGPT 最终远程独立复审。P2-D 的 GDD v1.0 范围沿用 DEC-050、075～077、079、103～106。全部事件为诊断模拟。P3 接入真实移动、免伤与资源；P4 接入敌人生成、门禁和区域流程；P5-D 独立验收 CLEANER 死亡、恢复与正式传输。RVT-04 当前仅登记代表性工程检查，用户实际艺术判断待补。

PV-RISK-007 的贴墙可读性、011 的正式密集负载和 018 的 N04-S 实战输出窗口继续跟踪；008、009 的真实输入与工具限制仍按原责任复验。其余 PV-RISK-001～021 延续[原风险表](../../PROTOTYPE_REPORT.md)。RVT-06 和 P2-F/P6-C 综合帧时间仍待测。用户通过首轮或提出带片段、时点的修改意见后，再继续本批后续工作。
