# P2-C 正式归档 · CLEANER、普通敌人与弹丸

2026-12-05。用户已完成第三轮实际艺术验收，接受 CLEANER、三大普通敌人模型族、N04-S 分件、R2 三类自发光弹丸及当前近墙视觉结果，无补充修改意见。下列资产在 P2-B 正式 M 房隔离展示中达到 **Visual Verified**。正式玩法接入和实战验收属于后续批次。GDD 维持 v1.0，本次决定为 DEC-106。[现行美术规格](../../ART_DIRECTION.md) · [正式决策](../../DECISIONS.md) · [阶段与后续责任](../../ROADMAP.md)

| 验收主体 | 已完成的工作及边界 |
| --- | --- |
| Codex 技术自测 | 从空缓存导入和独立启动，复跑受影响的 P2-A/B/C 检查，对照第三轮实物、原图、动画、掩模和逐样位数据。[最终工程回归](final/regression.json) · [原始证据复核](final/evidence-check.json) |
| 用户实际艺术验收 | 首轮要求修改，R1 反馈白弹仍有受光灰面，R2 接受全部指定资产并实看近墙。未结风险按下表移交。 |
| ChatGPT 独立复审 | P2-B 固定提交 `3d56a14dc0a527591e7ac6183e0a777b2d6505b0` 已通过最终远程复审。ChatGPT 读过 P2-C 三轮报告和用户提供的画面，认可方向。本次 **P2-C 固定远程提交的独立复审待执行**。P2-D 待单独授权。[P2-B 归档](../p2-b/ARCHIVE.md) |

## 三轮画面与用户意见

| 轮次 | 画面与修订依据 | 原始记录 |
| --- | --- | --- |
| 首轮 | 完成 Blender 模型族、Godot 包装和三弹；白弹有深色边框，N 有斜环。用户看过实景、动态和近墙对照后要求修改。 | [首轮总览](FIRST_LOOK.md) · [CLEANER 四视](models/cleaner-four-views.png) · [敌人四朝向](gallery/families.png) · [原速](projectiles/motion.gif) · [近墙](wall/README.md) |
| R1 | 用户要求去白弹黑边、使敌弹融入三维场景并取消 N 环纹。R1 改成带柔晕的暖橙球、深紫球，保留白色实体与短尾。用户实看后指出白弹仍有明显受光灰侧面。 | [修订记录](r1/README.md) · [前后实拍](r1/before-after.png) · [原速](r1/motion.gif) · [近墙](r1/wall/README.md) |
| R2 | 三类主体统一为 Unshaded，采用局部三维晕层，保留实体深度。用户第三轮确认通过。各轮报告中的「待验收」保留其记录当时的状态。 | [三版同机位实拍](r2/three-versions.png) · [1920×1080 综合实景](r2/combined.png) · [三弹原速 GIF](r2/motion.gif) · [近墙原速 APNG](r2/wall/near-motion.png) · [R2 全部记录](r2/README.md) |

三版拼图从上到下为首轮、R1、R2，从左到右为玩家、Y、N，九个面板已与对应原图裁片逐像素核对。全景使用 21×17 格正式 M 房、不透明墙体、+Z 侧 68° 透视、镜距 36、垂直 FOV 34.5°、目标 (0,0,1.9)；拼图用镜距 4 的检视画面。判断运动与尺寸可直接查看上表的原速动态和 1080p 全景。

## 验收资产与制作来源

模型尺寸为宽 X × 高 Y × 长 Z，单位为地板格。五个包装复用四个原创 GLB，根位于地面 XZ 包络中心，Godot 前向为 −Z。下表状态均为 **Visual Verified**。[完整分件、变换与导出 SHA-256](models/models.json) · [Godot 导入实读](models/imported-models.json) · [模型运行目录](../../../assets/models/p2_c/)

| 编号、对象与包装 | 实际几何与材质 |
| --- | --- |
| AS-C01 CLEANER · `cleaner.tscn` | 0.94×0.24×0.98，440 渲染顶点、188 三角面。`AxialKeel`、`NoseCap`、`ShellPort`、`ShellStarboard`、`SubWingPort`、`SubWingStarboard` 构成纵梁、鼻与翼壳、翼底。Center (0,0.12,0)、Forward (0,0.12,−0.49)、Muzzle (0,0.12,−0.505)。 |
| AS-C02 N01/N04、N04-S · `block_black.tscn`、`block_shield.tscn` | 0.82×0.64×1.25，40 顶点、18 三角面。`BlockBody` 和 `PyramidFront` 独立闭合，四个端面角点重合于 Z=−0.105，锥尖 (0,0.32,−0.625)。N04-S 单独使用白锥，主体保持黑色。 |
| AS-C03 N02/N03/N03-R · `cylinder.tscn` | 圆柱直径 1.00、高 0.77，192 顶点、188 三角面。侧面径向法线，端面平法线。 |
| AS-C04 S-V01/S-V02 · `sphere.tscn` | 黑色球形病毒核心直径 1.18，762 顶点、1,520 三角面，连续平滑法线。 |
| AS-B01、AS-B02、AS-S03 | 白色玩家弹、Y/N 共用球体与各自材质见下表。AS-S03 保留原编号，由 N 表面环纹改为 N 材质及局部辉光，沿用一项资产职责。[替代决定和 RVT-03](../../ART_DIRECTION.md) |

模型源自项目原创的 Blender 5.3.0 参数化生成、分件与法线设置。仓外美术根 `NieR-Panda-Art` 的 `scripts/p2_c_models_v1.py` 生成 `source/p2-c-v1/{cleaner,block,cylinder,sphere}.blend`。初始导出与重开重导 GLB、运行 GLB 逐件同散列。`backups/p2-c-models-v1.zip` 的 13 项与源、预览、导出和脚本一致。Godot 侧的材质、Shader、场景、检查和实拍由项目制作。GLB 自包含，使用几何和常量材质。归档的再分发依据与各模型生成方法见[制作与权利记录](models/MODELS.md)。

## R2 弹丸正式视觉基准

| 世界单位 | 玩家弹 · AS-B01 | Y · AS-B02 | N · AS-B02 / AS-S03 |
| --- | --- | --- | --- |
| 主体与颜色 | 高亮中性白长方体 | 明亮暖橙实心球 | 较暗的深冷紫实心球 |
| 主体尺寸 | 长 0.52，宽、高各 0.22 | 直径 0.40 | 直径 0.40 |
| 局部外晕最大伸出 | 各局部面法向 0.028 | 球半径向外 0.036 | 球半径向外 0.032 |
| 尾长 / 中心高度 / 参考速度 | 0.14 / 0.58 / 16 格每秒 | 无 / 0.58 / 5 格每秒 | 无 / 0.58 / 5 格每秒 |

白弹正方形截面绕长轴旋转 45°，几何 JSON 按 XYZ 记录其旋转后包络 0.22×0.22×0.52，与上表长宽高一致。Y/N 共用 `shot_sphere.tres`。玩家、Y、N 三个包装以 Unshaded 主体与克制的局部透明外晕融入场景，保留正常深度测试；全部关闭实时投影，每枚 Light3D 和碰撞对象数均为零。玩家弹取消黑色描边，N 取消装饰环，用暖橙与深冷紫的色相、主体亮度区别 Y/N。尾与晕层排除在参考碰撞范围以外。沿用 P2-B 全局环境。尺寸与速度属于视觉试制，以 P3 后续正式判定为准；抵消资格、伤害、净化、擦弹等仍依 GDD v1.0。[R2 几何实读](r2/geometry.json) · [玩家/Y/N 场景与 Shader](../../../assets/projectiles/p2_c/) · [GDD](../../GDD.md)

## 逐项技术复核

| 测试 | 原始口径与结果 |
| --- | --- |
| 改灯与墙体投影 | 西墙同样位切换墙体投影并将方向光水平翻转 180°。同机位几何掩模内缩一像素后，对原图逐通道比较。玩家 157、Y 208、N 217，共 582 个内部像素，两项对照最大 RGB 差均为 0/255。相同几何的受光灰材质正对照两项均发生变化。[对照实拍与方法](r2/lighting/README.md) |
| 白弹与三背景 | 侧面 5×5 样区的 RGB 中位数从 R1 的 (226,231,236) 变为 R2 的 (253,253,253)。远侧白墙、淡地板、黑色敌人三处，白弹主体显示灰度中位数均为 252/255，Y 为 180、180、182，N 为 78、78、77。[白弹切面](r2/white-facets.json) · [背景样图与实测](r2/backgrounds/README.md) |
| 原速间隙 | 50 Hz 采样 1 秒，Y/N 实体表面相距 0.20 格。每帧穿过两颗弹心的三行中，各通道与空场差小于 8/255 的连续列数为 7 列（19 帧）或 8 列（31 帧）。GIF 50 帧均与对应原帧量化结果一致。近墙原速 APNG 的 72 帧也分别与原 PNG 像素一致。[轨迹与间隙](r2/motion.json) |
| 外晕与穿墙 | 中央、近墙指定样位比较开关 Halo 的彩帧。实体外通道差达到 8/255 的像素中心，到最近实体投影像素中心的最大距离为 √5 ≈ 2.24 px，出现在近墙 Y。低于阈值的光晕未计入。三种弹完全置于不透明墙内，各自 80×80 区域与空房逐通道差为零。[实测](r2/wall/halo.json) |
| 近墙覆盖 | CLEANER、玩家、Y、N 各 51 个样位。三版共用的 204 行位置、几何覆盖与遮挡计数一致，颜色对比计数随修订单列。近墙 CLEANER 中心距 0.43 格，朝 −Z 可见 680/1110，转 180° 可见 1049/1100。玩家距墙 0.26 格可见 269/325，Y/N 距墙 0.20 格各为 300/350。[原图、样点与动态](r2/wall/README.md) |
| 实物与独立运行 | 本次对工作树、第三轮受审隔离副本和干净副本逐文件校验。13 个模型文件、12 个弹丸文件、22 个展示与检查文件相同。独立空缓存、无插件工程完成导入、正式 Main 图形启动、P2-A 网格、P2-B 房间和六种布局、P2-C 模型、弹丸及综合展示共八项，全部退出码 0。复渲的四张图与两份 JSON 和验收件逐字节一致。[回归与散列](final/regression.json) |
| 负载口径 | RTX 5060 Laptop GPU，Godot 4.7.2、Vulkan Forward+、4× MSAA、1080p。五个机体加九枚弹，预热 120 帧、记录 240 帧，平均 143.87 FPS、6.951 ms，82 次绘制、41,158 个图元。高密实战另验。 |

## 未结风险与责任

| 编号 | 已观察的边界与后续验收 |
| --- | --- |
| PV-RISK-007 | CLEANER 部分朝向近墙仍遮挡。高亮白墙与白弹交接需运动复验。P2-E 覆盖四房型与大型实体，P2-F 复核综合视觉，P3 结合合法接触边界和弹丸危险可读性复验。无环纹 N 在真实混合弹幕中的辨识、局部外晕高密叠加也纳入综合复验。 |
| PV-RISK-008 | 正式瞄准、射击，以及其他 DPI 和窗口输入体验。 |
| PV-RISK-009 | MCP 底层鼠标输入与备用验证方法。当前六布局使用合成输入。 |
| PV-RISK-011 | 正式高密负载下的透明外晕绘制开销、帧时间 P95/P99 及长期资源回收。 |
| PV-RISK-018 | N04-S 真实部位命中与绕行输出窗口。D03 黑白交界、同时接触、体内弹丸裁决留至 P3-C。 |

## 公开证据与历史原件

公开范围包含四个原创 GLB 及其导入配置、Godot 包装与 Shader、隔离场景、测量和拼图脚本、三轮实拍及 JSON。首轮 31 件、R1 30 件在公开文本清理前与仓外原件和原散列清单逐件一致。首轮、R1 的可运行弹丸资源分别按 8、10 个文件另存于本地修前副本。原始日志、未压缩捕获帧、编辑源、备份、工具程序与用户提供的原作参考图留在仓外。首轮公开报告中的本机 Godot 安装路径改为变量；Git 对文本的 LF 规范化另计。可分别追溯原始物理文件和公开成品。[修前运行资源散列与逐帧核查](final/evidence-check.json)

公开审查覆盖相对父提交的完整文件清单、文本路径与认证信息、四份 GLB 容器及外部引用、54 个 PNG（含 3 个 APNG）与 3 个 GIF 的像素及元数据。共解码 417 帧；PNG 只含图像、色彩、像素密度或动画控制分块，GIF 扩展只有循环与帧控制。图像内容为项目实渲、测量裁片或其对照。历史测试日志中已经公开的两处工程目录例子仍按原记载。私有配置和仓外美术源不在本批公开清单内。

## 独立复现

在干净检出的正式工程根运行。`$godot` 指向 Godot 4.7.2 控制台程序，`$python` 为带 Pillow 的 Python。图像测量需图形渲染。下例新建仓外输出目录，以免覆盖历史证据。

~~~powershell
$out = Join-Path ([IO.Path]::GetTempPath()) ("p2c-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $out, "$out/frames", "$out/gallery" | Out-Null
$s = 'res://scenes/visual_tests/p2_c'
& $godot --headless --path . --import
& $godot --headless --path . --script "$s/check_models.gd" -- "$out/models.json"
& $godot --path . --resolution 1920x1080 --script "$s/check_projectiles.gd" -- "$out" "$out/frames"
& $godot --path . --resolution 1920x1080 --script "$s/check_gallery.gd" -- "--capture-dir=$out/gallery"
& $godot --path . --resolution 1920x1080 --script "$s/check_round_backgrounds.gd" -- "$out/backgrounds"
& $godot --path . --resolution 1920x1080 --script "$s/check_round_lighting.gd" -- "$out/lighting"
& $godot --path . --resolution 1920x1080 --script "$s/check_round_envelopes.gd" -- "$out/halo.json"
& $godot --path . --resolution 1920x1080 --script "$s/wall_check.gd" -- "--wall-out=$out/wall" --wall-motion-frames
& $python tools/p2_c/projectile_motion.py "$out/frames" "$out"
~~~

人工查看可在 Godot 打开 [inspection.tscn](../../../scenes/visual_tests/p2_c/inspection.tscn) 按 F6，按 1 查看综合房间、3 查看敌人、4 查看弹丸、5 播放原速轨迹、6 进入近墙专项，Tab 返回。可与固定提交内的三轮图像并排复看。[开发日志](../../DEV_LOG.md) · [测试日志](../../TEST_LOG.md)

## 2026-12-05 · 固定远程提交独立复审补记

用户在 P2-D 启动授权中确认，ChatGPT 已对正式 `main` 的 P2-C 固定提交 `c41bb66a6e0f8cd96a4fdd1929f2f7704a72f324` 完成最终远程独立复审，通过，无阻塞性修正。以上三轮记录保留归档当时的状态。[下一批首轮记录](../p2-d/FIRST_LOOK.md)
