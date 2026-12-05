# P2-B 环境与画面基准 · 验收归档

2026-12-05。用户已查看并接受最终 1920×1080 运行画面，M 型房当前基准为 **68° 固定斜俯透视、镜距 36、垂直 FOV 34.5°**。本批交付 WB-02 及 WB-09、WB-10 的必要基础。正式父提交为 [01b75ff640bfdf991b8c924ff335ae4730164e45](https://github.com/FreeGiv1ng/NieR-Panda/commit/01b75ff640bfdf991b8c924ff335ae4730164e45)。

![最终运行画面，双门封锁、五格生命、连续能量条、断开十字准星](final/room-closed.png)

| 验收环节 | 结论与证据 |
| --- | --- |
| Codex 技术自测 | 最终构图、几何、量块遮挡测量、窗口映射及回归完成。人工焦点专项通过。指标及剩余风险见下文。 |
| 用户实际艺术验收 | 首轮接受地板、墙块、斜纹门禁、场外密度、灯光、阴影、底部 HUD、准星及留边。复看后决定由 60° 改为 68°；查看调整 FOV 后的实际运行原图，明确回复「画面通过，按此归档」。 |
| ChatGPT 复审 | P2-A 父提交最终远程独立复核通过。P2-B 首轮成果已由 ChatGPT 阅读 FIRST_LOOK、两份 JSON 及三张实际截图复审。P2-B 最终固定提交待另行远程独立复核。 |

## 房间、材质与资产

独立[测试场景](../../../scenes/visual_tests/p2_b/inspection.tscn)包含固定分辨率的 SubViewport、房间、HUD 和准星。房间脚本依据奇数行列生成地板、外围墙环、双门和底座。正式场景仅实例化一间 M 型测试房，诊断量块可用 D 显隐。每格一世界单位，XZ 为地面，+Z 为入口与相机侧。净场 21×17，共 357 格；外包络 23×19。74 个独立白墙位置和六个门禁位置构成外围 80 个格位。两端门禁各占 X=−1、0、1，门槛格心分别位于 Z=+9 和 −9。G 切换后，门洞和短通路净宽均为三格。[开放状态](final/room-open.png)

| 资产及表现 | 实际配置、来源与状态 |
| --- | --- |
| AS-E01 地板 | Y=0 的单一平面。原创 shader 在世界坐标半整数处绘制约 0.024 格宽的抗锯齿格线。底色 #D4CEB8，粗糙度 0.86、镜面 0.16。最终画面远、中、近格心均为 #DBD5BE。 |
| AS-E02 墙块 | 复用项目 P2-A 自制立方体网格，外包络 1×1×1，0.02 格三段倒角，不透明。独立白墙材质 #EDECE7、粗糙度 0.67、镜面 0.24。逻辑边界取格心 X/Z 各 ±0.5、Y 从 0 到 1。 |
| AS-E03、AS-S04 门禁 | 同一几何配原创程序化红色斜纹，轴向每格两周期，红色占约 40%。本批提供开闭两种静态状态。 |
| AS-E04、AS-E05 基础环境 | 原生程序化双层底座、短通路、分组矩形台面与阶片。物体位于战场外及下层。 |
| WB-09、WB-10 基础工作 | 中性白方向光，旋转 (−55°,−134°,0°)，能量 0.62，阴影不透明度 0.77；环境补光 0.57，SSAO 半径 0.6、强度 0.65。固定线性曝光 1，4× MSAA，墙地 E0。HUD 生命格 5×32×16 px，间距 6 px，连续能量条 184×8 px，距底 40 px。H 切三组视觉数据。[HUD 试样](final/hud-sample.png) |

以上运行资产在本批隔离场景达到 **Visual Verified**。玩法接入和正式资产最终验收留给对应批次。新增网格摆位、材质、shader、HUD 为项目原创；唯一复用 GLB 的 SHA-256 为 `d63e8f4b0b9dd430b50dc03c05aef15cfd266b14a68cc29f0790e4a83c8c5f54`，来源、构建与尺寸可回溯至 [P2-A 资产记录](../p2-a/ARCHIVE.md)。公开图片取自本项目 Godot 实际渲染；仓外美术源、插件及私有配置、原始人工日志均留在本地。

## 相机决定与未结遮挡

最终相机位于 (0,33.37862,15.38584)，朝向 (0,0,1.9)。68° 早期对照的远门接近画面顶边。最终保留镜距与目标，垂直 FOV 由 32° 放宽至 34.5°。远端门槛上方留 48.07 px，近端底座与 HUD 相隔 39.43 px。净场四角投影，按远左、远右、近左、近右排列，分别为 (502.3,119.7)、(1417.7,119.7)、(415.4,857.4)、(1504.6,857.4)。[最终图形检查](final/room-check.json)

| 真实机位 | 近侧三枚 0.8×0.24×0.8 量块，各自顶面 | 距墙 0.14 格的薄片顶面 | 距墙 0.55 格的薄片顶面 |
| --- | --- | --- | --- |
| [60° 首轮，FOV 32°](occlusion.png) | 63/81 | 0/81 | 81/81 |
| [68° 对照，FOV 32°](angle68.png) | 72/81 | 18/81 | 81/81 |
| [68° 最终，FOV 34.5°](final/occlusion.png) | 72/81 | 27/81 | 81/81 |

每个量块顶面取 9×9 个采样点，对照真实帧中量块关闭与开启时的同像素差。两种 68° 机位视点相同，FOV 调整会改变采样落点。贴墙低目标仍部分遮挡。首轮图像、原始测量、调参理由保留在[首轮记录](FIRST_LOOK.md)。

## 窗口、输入与人工焦点专项

固定 1920×1080 内容画布等比缩放。D02 使用 120 DPI（125%）。最终机位独立运行 Win32 窗口，21 个样本的目标客户区坐标、Win32 读回与 Godot 事件坐标逐一吻合。17 个有效样本用最终相机矩阵独立投回设计画布，最大误差 0.00032 px。黑边的移动、点击均无有效 XZ，未改变计数。六种布局的独立数学及程序化输入检查也通过，包含奇数尺寸边缘。[真实窗口输入](final/windows-input.json) · [六种布局](final/display-contract.json)

| 实测客户区 | 有效内容矩形 (x,y,宽,高) | 运行帧 |
| --- | --- | --- |
| 1920×1080 | (0,0,1920,1080) | [正常](final/room-closed.png) · [白墙准星](final/reticle-wall.png) · [场外准星](final/reticle-surround.png) |
| 1280×720 | (0,0,1280,720) | [16:9 小窗口](final/small.png) |
| 1200×900 | (0,113,1200,675) | [上下留边](final/narrow.png) |
| 1680×720 | (200,0,1280,720) | [左右留边](final/wide.png) |

**焦点专项由用户在真实 Windows 桌面手动完成。** 使用当时的 60° 房间、1280×720 独立窗，开启输入日志，用户切换窗口、移动鼠标、点击并按 P 取样。回读 5 组有恢复首击的 `focus_out → focus_in → click`；各组失焦与恢复时计数一致，首击只增 1，投影正确，Alt/Tab 均已释放。首击时标 47309、55308、82861 ms 的三组随后均有 P 采样，确认左键也已释放。另两组分别有额外一次点击或缺少后续 P 采样。无点击的切换和尾段保留在证据内。此次结果补齐首轮缺失的事件配对；首轮原始报告保留 `incomplete`，68° 的原生布局回归单列焦点 `not_run`。[人工专项脱敏事件与逐轮核对](manual-focus.json) · [原始缺口](windows-input.json)

## 性能、回归与后续责任

同一 D02（i7-14650HX、32 GiB、RTX 5060 Laptop GPU）运行 Godot 4.7.2、Vulkan Forward+，1080p、4× MSAA、垂直同步。预热 120 帧，记录后续 240 帧的平均墙钟间隔及采样末帧渲染统计。

| 基础静态场景 | 平均 FPS | 平均间隔 | 绘制调用 | 图元 |
| --- | ---: | ---: | ---: | ---: |
| [60° 首轮](room-check.json) | 143.92 | 6.948 ms | 50 | 30,486 |
| [68° 最终](final/room-check.json) | 143.89 | 6.950 ms | 44 | 30,422 |

在空临时副本中使用父提交的根配置、主场景、P2-A 试件和本批场景，重新导入并独立运行。P2-A 图形回归和 P2-B 最终图形检查均为零失败。正式主场景保留，既有本机插件启用差异与 AGENTS.md 工作树差异排除在本批提交外。冻结玩法原型固定在 `6bd2361a9757a13745848a8b0cc341e8ef0e304b`，工作树干净。[干净副本回归](final/clean-regression.json)

- **PV-RISK-007**。P2-C 使用正式 CLEANER 与三类弹丸复验近墙可读性；P2-E 覆盖四房型、Boss 和大型功能实体；P2-F 综合复验。完整墙体及其通行边界继续适用。
- **PV-RISK-008、009**。本批验证 M 房的人工恢复首击与 Win32 投影。正式控制、不同 DPI 及 MCP 底层鼠标按钮路径按后续阶段复验。
- **PV-RISK-011**。静态房均值用于后续对照。高密度弹幕、P95/P99、长时回收及综合性能待正式负载。

## 本地复现

在工程根目录使用已安装的 Godot 4.7.2。首次打开先导入资源。在编辑器中选中 `scenes/visual_tests/p2_b/inspection.tscn` 后按 F6，或执行以下 PowerShell 命令。G 切门，D 切量块，H 切 HUD 试样。开启输入日志后，P 记录光标与按键状态。人工取样与 Win32 自动化分别运行。

```powershell
& $godot --path . --resolution 1920x1080 res://scenes/visual_tests/p2_b/inspection.tscn
& $godot --path . --resolution 1920x1080 --script res://scenes/visual_tests/p2_b/check_room.gd
& $godot --headless --path . --script res://scenes/visual_tests/p2_b/check_display.gd
& $python tools/p2_b/native_window.py --godot $godotGui --out $newFolder --layout-only
& $godot --path . --resolution 1280x720 --log-file $privateLog res://scenes/visual_tests/p2_b/inspection.tscn -- --p2b-input-log
& $python tools/p2_b/check_manual_focus.py $privateLog --camera-report docs/evidence/p2-b/final/room-check.json --out $newJson
```

`$godot` 为控制台版，`$godotGui` 为同版 GUI 程序，`$python` 为 Python 3。另取新的输出目录和文件，原始日志保存在工程外。复核本批历史人工日志时，选用首轮 `docs/evidence/p2-b/room-check.json`。本批至此等待 ChatGPT 对固定远程提交独立复审。

## 2026-12-05 · 固定远程提交独立复审补记

ChatGPT 对 P2-B 正式 `main` 固定提交 `3d56a14dc0a527591e7ac6183e0a777b2d6505b0` 的最终远程独立复审已通过。按 DEC-104 随 P2-C.6 归档补记，前文记载的是 P2-B 同步当时的状态。近墙遮挡、正式输入及高密负载的后续责任继续按路线图跟踪。[P2-B 受审提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/3d56a14dc0a527591e7ac6183e0a777b2d6505b0) · [P2-C 归档及后续责任](../p2-c/ARCHIVE.md)
