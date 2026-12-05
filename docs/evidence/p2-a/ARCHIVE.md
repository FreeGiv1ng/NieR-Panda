# P2-A 三维资产生产工具链验收归档

2026-12-05。P2-A 验证了从可编辑 Blender 源文件到 Godot 独立运行的两条生产路径。受控的 Blender MCP 可读取、修改、保存和导出试件。离线 Blender Python 可从生成脚本重建三组稳定试件。正式工程用自包含 GLB，游戏运行只需 Godot。

| 验收环节 | 依据与状态 |
| --- | --- |
| Codex 工程自测 | 首轮 4 项通过、1 项失败、3 项受阻。用户与 ChatGPT 初审后授权 R1，修复依赖并补测。综合 8 项通过，失败、受阻及整项未测均为 0。 |
| 用户验收 | 用户已接受首轮和 R1 成果、综合复审结论及受控 MCP 剩余风险，授权正式归档与同步。 |
| ChatGPT 对本地材料的独立复审 | 首轮包 29 个文件、R1 综合包 73 个文件。已核综合包清单 72/72、两包内同名首轮材料除追加日志外一致、32 项锁与安装及审查记录对齐。已读原生调用、网格、材质及六张真实截图，BTV 八项技术证据复审通过。此轮核查以已交付材料为对象，未在开发机重跑工具或重新扫描 wheel。 |
| ChatGPT 对最终远程归档的独立复核 | P2-A 归档当时待复核。P2-B 启动时已确认[固定提交 01b75ff640bfdf991b8c924ff335ae4730164e45](https://github.com/FreeGiv1ng/NieR-Panda/commit/01b75ff640bfdf991b8c924ff335ae4730164e45)的最终远程独立复核通过，无需修正。随 P2-B 归档补记。 |

综合复审包的 SHA-256 为 `b58fa75a63d64556ff47e9fa2ec813b86aad87847a33b6d4582a93f286fd172c`。ChatGPT 独立解析两份立方体 GLB，确认 Mesh、Accessor、BufferView 和二进制几何缓冲区完全相同，材质名、颜色与粗糙度按预期改变。通过 GitHub 连接器核到当时的远程基线 `99f1817215b14079c226250fabd147ef040aabec`。正式制作仍按 GDD v1.0 管理，P2-B 待单独授权，RVT-01～06 待正式视觉验证。[路线图](../../ROADMAP.md) · [工具链操作说明](../../ART_PIPELINE.md)

## BTV 逐项结果

| 编号 | 首轮 → 综合 | 观察结果与复核依据 |
| --- | --- | --- |
| BTV-01 工具与许可 | 失败 → 通过 | 原配 h11 0.14.0 命中公告，httpcore 1.0.7 的版本约束阻止单独升级。R1 保持工具主体与协议，改用 httpcore 1.0.9、h11 0.16.0，重新解析全树。32 个 wheel 按固定散列离线安装，`pip check` 退出 0。 |
| BTV-02 受控连接 | 受阻 → 通过 | 同一原生 Codex 客户端实际枚举 Blender 和 Godot。Blender 仅监听回环地址。Safe Mode 拒绝测试导入，允许在副本中修改材质。两端同时可读，停启后原客户端重新读到修改件。 |
| BTV-03 读取 | 受阻 → 通过 | 原生调用读到三组试件的层级、四个网格、局部变换、尺寸及材质。立方体有 96 个源顶点，圆柱有 128 个源顶点、64 个平滑面。 |
| BTV-04 建模与修改 | 通过 → 通过 | 首轮核对倒角、黑白分件接面、圆柱径向法线。R1 以 MCP 将白色立方体副本改成 R1_Teal，线性底色为 (0.04, 0.53, 0.28)，粗糙度从 0.68 调至 0.32。 |
| BTV-05 真实预览 | 通过 → 通过 | Blender 从重开的三份源文件渲染两个视角。R1 在相同光照、视角下渲染修改前后画面。 |
| BTV-06 可编辑源与导出 | 通过 → 通过 | 稳定试件重开并导出三份 GLB。R1 修改件在独立、离线、无插件的 Blender 中重开，实读 188 个三角形。重导 GLB 与 MCP 导出逐字节相同，均为 11,392 字节。 |
| BTV-07 Godot 导入与渲染 | 通过 → 通过 | 正式隔离场景实例化三份 GLB，四个网格均通过检查。Blender 进程退出后，在无插件 Godot 工程中渲染白色与青绿对照件，几何与法线一致，材质区分正确。 |
| BTV-08 回退、清理与恢复 | 受阻 → 通过 | Python 在独立目录重建后，三份 GLB 与首轮同散列。仓外备份实解包核对 9 个文件。R1 补齐同客户端停止、重连及环境恢复。Blender 进程、测试监听和隔离服务均已退出。 |

**原始测量与公开摘录。** 版本、依赖实件及原生连接对应 BTV-01～03。首轮重开、Godot 读取、R1 重导及备份恢复记录对应 BTV-04～08。原始会话与仓外源文件可由本机维护者查核。[固定锁](r1/deps/windows-cp314.lock.txt) · [依赖核对](public/dependencies.json) · [原生调用摘录](public/native-summary.json) · [首轮重开与导出](reopen_export.json) · [R1 重开与重导](r1/reopen-modified.json) · [首轮 Godot 实读](godot-standalone.log) · [R1 独立运行](r1/modified-godot/independent.log) · [备份恢复散列](backup.json)

公开摘录中的原件 SHA-256 按本机留存或复审包中的原始字节计算。Git 按项目约定将公开文本行尾规范为 LF；对照工程的脚本和场景另移除了文件末尾空行。GLB 保留原始字节，四张 Blender 图仅移除文本与 EXIF 元数据。

| 观察内容 | 实际截图 |
| --- | --- |
| Blender 正反两视角，共三组试件 | [白锥一侧](public/blender_front.png) · [背向](public/blender_reverse.png) |
| R1 相同灯光下修改材质 | [白色原件](public/blender-before.png) · [青绿副本](public/blender-after.png) |
| Godot 独立运行 | [三组试件](godot.png) · [白色与青绿对照](r1/modified-godot/independent.png) |

四张 Blender 公开图保留渲染像素，移除可能携带源文件路径的元数据。首轮和 R1 的完整复审包、原图及原始散列留在本地。

## 经验证的工具与运行边界

| 组件 | 固定版本与使用条件 |
| --- | --- |
| 建模、预览、交换 | Blender 5.3.0，构建 `02f0899d78e3`，Steam 发行，Blender Foundation 签名。内置 Python 3.13.13、bpy、bmesh、Cycles CPU 和 glTF I/O 5.3.43。仓外保留可编辑源、生成脚本、预览及备份。 |
| 受控编辑 | mcp-for-blender 2.5.0，插件 2.2，协议 18，GPL-3.0-or-later。对照了发行 wheel 的 28 个模块文件，其中 27 个与固定提交相同，发行包独有的遥测配置模块另核散列。Codex App Server 0.173.0-alpha.4.1 以一次性会话调用，工具集列出四项，实调 get_addon_status、get_scene_info、execute_blender_code。[上游固定提交](https://github.com/ahujasid/mcp-for-blender/commit/69efd711b98d028424098e6deeb77f0327e2dcd6) |
| 依赖 | Windows x64、独立 CPython 3.14.5、pip 26.1.1。R1 重锁并核对 32 个 wheel 与 50 个许可或通知文件。2026-12-05 查询时 PyPI、OSV 对这组具体版本均返回零项已知公告。数据库覆盖、系统及内嵌原生库仍有边界。换版本或平台须重新审查。 |
| 引擎与编辑器桥 | Godot 4.7.2.stable.official.ed1daf0bf、GDScript、Forward+。Godot MCP 采用原有插件 0.1.0、既有本地端口补丁及固定提交 `20ca9bd083ad752d81fdcd7913cf217712512597`。编辑器截图有一次返回缓存帧，另取得实际游戏帧与独立运行结果。[接入与许可记录](../../MCP_SETUP.md) |

Blender 使用工厂设置、独立用户目录、离线模式、关闭自动脚本与启动查更。遥测已明确拒绝，十项在线集成均关闭。测试时 Blender、Godot 分别监听回环端口 19876、16510。Blender 插件 Socket 无认证和加密，拥有同机访问权的进程可直接连接。服务端 Safe Mode 的 AST 检查仅覆盖经该服务发出的调用。正式使用限于受控副本和按需短时启动，停止后查监听。网络观测包含运行状态和 TCP 采样，未做全时段抓包。

## 试件与交换约定

采用公制、比例 1，1 格对应 1 世界单位。根 Empty 放在底面中心。应用分件旋转与缩放，根到各网格为恒等变换。Blender 为 Z 向上、+Y 向前，GLB 选 +Y Up。在 Godot 实测映射为 `(x,y,z) → (x,z,−y)`，地面为 XZ，试件正面指向局部 −Z。导出时仅选择根和子网格，保留命名、法线与 PBR 材质。本批试件关闭动画、相机、灯、未用 UV，由包装场景定位。[试件目录](../../../assets/models/visual_tests/p2_a/) · [隔离场景](../../../scenes/visual_tests/p2_a/inspection.tscn)

| 试件 | Godot 直接观察 | 稳定 GLB SHA-256 |
| --- | --- | --- |
| cube | 尺寸 (1,1,1)，底高 0。倒角 0.02、3 段，Godot 有 384 个渲染顶点和 564 个索引。 | `d63e8f4b0b9dd430b50dc03c05aef15cfd266b14a68cc29f0790e4a83c8c5f54` |
| assembly | 黑主体与白锥各一个命名网格及材质，接面 Z=−0.45，四角重合。尖端在 (0,0.35,−1.10)。 | `8659ebf109543f651d5747a64df65073639e636de2fa1ea9df6531e5d6e7247e` |
| cylinder | 尺寸 (0.94,1.10,0.94)，侧面平滑、端面平直，读到 128 个径向法线采样。 | `94ca65add86f87d6b97b1d6dd3b3dac15a7f1d5a9a40d440bc16fdf18c5c19ff` |

R1 的青绿副本只改变材质。无插件 Blender 重导的 SHA-256 为 `fa8d4d2c31a52fa7dad85bf80445fa4cc6b1977b0302617a37f6f19cd97aeb2c`。独立 Godot 比对两件的顶点、法线和索引数组相同。仓外的首轮备份含三份源文件、生成脚本、三份 GLB 和两个预览，解包后逐项校验。备份与源位于同一磁盘。

## D02、字体与音频

| 项目 | 归档值和后续验证位置 |
| --- | --- |
| D02 设备 | Windows 11 专业版 24H2，26100.9711，x64。i7-14650HX（16 核、24 线程），32 GiB RAM，RTX 5060 Laptop GPU（8151 MiB，驱动 591.91）。显示输出 2560×1440、驱动报告 143 Hz，交流供电、Turbo。 |
| D02 渲染 | 实测视口 1920×1080，Vulkan 1.4.325，Forward+，4× MSAA。稳定 60 FPS、P95 ≤16.67 ms、P99 ≤25 ms 留待 P2-F 的代表性负载及 P6-C 的综合负载验证。必要时补 2× MSAA 对照。 |
| 字体候选 | Noto Sans SC Regular 2.004 覆盖专册的 881 个非空白码点。JetBrains Mono Regular 2.304 与 Noto 均覆盖 95 个可打印 ASCII。两者采用 OFL 1.1，实际分发时随附版权及许可。正式 UI 再验字重、回退和可读性。[字体与音频依据](resources.md) |
| 音频 | 母带 PCM WAV 48 kHz/24-bit，短音效 PCM WAV 48 kHz/16-bit，长音 Ogg Vorbis，必要时回退 PCM WAV。P2-F 使用原创或获许可的音段实测单轨、循环、Esc 和加载异常回退。正式三首音乐的身份、用途与再分发证据按 D09 逐曲核验。 |

## 从公开工程复核

在固定提交的干净副本中，把 Godot 4.7.2 的控制台可执行文件设为 PATH 可访问的 godot 命令，并以工程根目录为工作目录。以下 PowerShell 命令先导入三个模型，再以图形进程执行网格与材质检查。PNG 写入系统临时目录。

```powershell
$frame = Join-Path ([IO.Path]::GetTempPath()) ('p2-a-' + [Guid]::NewGuid() + '.png')
godot --headless --path . --import
if ($LASTEXITCODE -ne 0) { throw 'GLB 导入失败' }
godot --path . --resolution 1920x1080 --script res://scenes/visual_tests/p2_a/check_import.gd -- $frame
if ($LASTEXITCODE -ne 0) { throw '试件检查失败' }
```

期望输出为 `P2-A checks PASS failures=0`，图中应同时出现倒角立方体、黑白分件与深色圆柱。帧缓冲需实际图形设备。无图形环境可复核脚本、模型散列和归档帧。[检查脚本](../../../scenes/visual_tests/p2_a/check_import.gd)

要复核 R1，将对照目录单独作为工程根运行。该检查逐项比较模型顶点、索引、法线、材质名称、底色与粗糙度。两立方体应并列出现在截图中，输出以 `R1 comparison failures=0` 结尾。[对照工程](r1/modified-godot/) · [检查逻辑](r1/modified-godot/compare.gd)

```powershell
$comparison = 'docs/evidence/p2-a/r1/modified-godot'
$pair = Join-Path ([IO.Path]::GetTempPath()) ('p2-a-r1-' + [Guid]::NewGuid() + '.png')
godot --headless --path $comparison --import
if ($LASTEXITCODE -ne 0) { throw '对照件导入失败' }
godot --path $comparison --resolution 1920x1080 --script res://compare.gd -- $pair
if ($LASTEXITCODE -ne 0) { throw '对照件检查失败' }
```
