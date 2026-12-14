# 三维资产生产与复现手册

> 以下试件、验收菜单和命令对应历史工程。复现时请另行检出[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。当前分支仅保留正式运行所需的 P2 资源。

P2-A 确认两条可以独立使用的路线。需要边看边改时，用 Codex 原生 MCP 在 Blender 工作副本上编辑。需要批量生成、重建或排查交互会话时，用 Blender 自带的 Python 离线运行。两者都把可编辑源保存在仓外，导出自包含 GLB，交给 Godot 包装场景。P2-A 的三组试件用于校准交换流程。[验收与实测证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md) · [美术规范](ART_DIRECTION.md)

## 已验环境

| 组件 | 固定的制作环境 |
| --- | --- |
| Blender | Blender Foundation 签名的 Steam 5.3.0，构建 `02f0899d78e3`，内置 Python 3.13.13。 |
| Blender MCP | 社区 mcp-for-blender 2.5.0，插件 2.2，协议 18。固定主体及插件采用 GPL-3.0-or-later。[固定源码](https://github.com/ahujasid/mcp-for-blender/tree/69efd711b98d028424098e6deeb77f0327e2dcd6) |
| 项目依赖 | Windows x64，仓外 CPython 3.14.5 venv，pip 26.1.1。沿用主体，使用项目审查的 32 项 wheel 锁。原配 httpcore 1.0.7 / h11 0.14.0 未过审，此锁采用 httpcore 1.0.9 / h11 0.16.0。其余版本、来源及 SHA-256 随档。[固定锁](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/r1/deps/windows-cp314.lock.txt) · [审查摘录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/public/dependencies.json) |
| 原生客户端 | R1 用 Codex 0.173.0-alpha.4.1 的 App Server，经 stdio 建立一次性项目会话。本次桌面聊天没有热加载 Blender。 |
| 运行端 | Godot 4.7.2 Standard，构建 `ed1daf0bf`，Vulkan Forward+。Godot MCP 只参与开发检查，游戏直接引用 GLB。[Godot MCP](MCP_SETUP.md) |

## 仓外目录与恢复

下列 PowerShell 示例用 `$art` 表示本机与正式仓库并列的美术根目录，`$blender`、`$godot` 分别指向上表版本的控制台可执行文件。从正式工程根目录可取 `$art = Join-Path (Split-Path (Get-Location) -Parent) 'NieR-Panda-Art'`。编辑器安装位置由操作者在本机指定。

| 仓外相对位置 | 职责 |
| --- | --- |
| `source/`、`scripts/` | 保存稳定的可编辑 .blend、生成脚本和对应版本。 |
| `exports/`、`previews/` | 保存导出件与原始渲染图；审查后将必要运行件和公开证据纳入正式 Git。 |
| `tests/` | 每次使用新目录，保存工作副本、日志、锁和对照渲染。R1 的工具环境在 `tests/p2-a-r1-tools/`，原生客户端驱动在 `tests/p2-a-r1-control/native_check.py`。 |
| `backups/` | 按稳定版本打包源、脚本、导出和预览。恢复到空目录，核对每项 SHA-256 后再使用。P2-A 已实解包核对 9 项，同盘备份覆盖误改恢复。[恢复清单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/backup.json) |

## 启动、使用与关闭原生 Blender 会话

1. **准备副本。** 确认这次获准制作的资产和输出目录，再从仓外稳定源复制输入。复用 R1 已审查的 `session.ps1`、`prepare_scene.py` 和独立 venv。启动器会核对 Blender 可执行文件和插件 SHA-256，并拒绝复用已有会话目录。下面的启动命令会载入三个基准试件。后续批次改用对应资产时，在该批的仓外启动器副本中调整输入清单和准备场景，保留固定校验、离线设置和生命周期控制。

   ```powershell
   $toolRoot = Join-Path $art 'tests/p2-a-r1-tools'
   $launcher = Join-Path $toolRoot 'session.ps1'
   $sessionName = 'art-' + [guid]::NewGuid().ToString('N')
   $sessionDir = Join-Path $toolRoot $sessionName
   & $launcher -Action Launch -SessionName $sessionName
   ```

2. **核对实际监听。** 等待 `control/state.json` 生成后执行下面两条命令。应读到 `running=true`、`offline=true`、`allow_remote=false`，十个外部集成、遥测和自动启动均关闭。监听方应是此次启动的 Blender PID，唯一地址为 `127.0.0.1:19876`。范围或归属不符时，关闭本次启动的会话，先查原因。

   ```powershell
   & $launcher -Action State -SessionName $sessionName
   Get-NetTCPConnection -State Listen -LocalPort 19876 | Select-Object LocalAddress,LocalPort,OwningProcess
   ```

3. **加载原生工具。** 以仓外 `native_check.py` 为已验证的客户端样例。原件写入 R1 证据并操作固定试件，留作历史依据。为新批复制一份，把 `session`、`output`、`log` 指向本次会话、输出和新的日志，并在 `switch()` 的启动器调用中传入同一 `-SessionName`。修改测试主体中的对象名、操作和保存目标以匹配本批；保留握手、征询处理和关闭逻辑。样例同时测试 Godot 时，先按 Godot MCP 手册打开正式主场景并确认回环桥可用。

   客户端从正式工程目录启动 `codex app-server --listen stdio://`，发送 `initialize`（启用 `experimentalApi`）、`initialized`，再用 `thread/start` 创建 `ephemeral=true` 的会话。在该请求的 `config["mcp_servers.blender"]` 设置 stdio 启动命令为仓外 venv 的 `Scripts/python.exe`，参数为 `-I -m blender_mcp`，按下表传入会话环境。配置只在当前会话生效。

   | 会话设置 | 值 |
   | --- | --- |
   | `BLENDER_HOST`、`BLENDER_PORT` | `127.0.0.1`、`19876` |
   | `BLENDER_MCP_SAFE_MODE`、`DISABLE_TELEMETRY`、`BLENDERMCP_NO_UPDATE_CHECK` | `1`、`true`、`1` |
   | `BLENDERMCP_ADDONS_DIR`、`APPDATA`、`XDG_CONFIG_HOME` | 本次会话内的 `scripts/addons`、`roaming`、`config` |
   | `enabled_tools` | `get_addon_status`、`get_scene_info`、`execute_blender_code`、`look` |

4. **读取再编辑。** 用返回的 `thread.id` 调 `mcpServerStatus/list`（`threadId`、`serverName="blender"`、`detail="toolsAndAuthOnly"`），核对四项工具。再调 `mcpServer/tool/call`（`threadId`、`server="blender"`、`tool`、`arguments`），先读 `get_addon_status` 和 `get_scene_info`。首次遇到遥测征询，客户端对该征询回复 `action="decline"`，再核 `telemetry_consent=false` 和协议 18。用受控 bpy 调用读对象及网格，编辑工作副本，记录修改前后的几何、材质、截图或渲染。R1 用前三项工具完成实测，第四项只验证了枚举。[原生调用摘录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/public/native-summary.json)

5. **恢复及收尾。** 另存新 .blend 和选定的 GLB，再做引擎对照。需要验证重连时，在同一原生客户端内执行 `Stop`，确认 19876 已释放；执行 `Start`，确认同一回环监听，重新读取场景和刚保存的材质。结束时发送 `Quit`，等待本次进程退出，关闭本次 App Server 的 stdio，并复查监听数为零。共存时 Godot 桥在 Blender 停止期间仍可读取 `Main`；收尾时恢复 Godot 原来的开关状态。

   ```powershell
   & $launcher -Action Stop -SessionName $sessionName
   @(Get-NetTCPConnection -State Listen -LocalPort 19876 -ErrorAction SilentlyContinue).Count
   # 需要重连时才执行 Start，并在原客户端重新读取。
   & $launcher -Action Start -SessionName $sessionName
   # 完成最后一次调用后关闭。
   & $launcher -Action Quit -SessionName $sessionName
   ```

回环 Socket 无认证、无加密，其他本机进程可接入。Safe Mode 约束允许的 Python 操作，Blender 仍以当前用户权限读写文件。仅在可信本机、指定副本和实际操作时段启用。启动器使用工厂设置、离线模式和禁用自动脚本。固定依赖发生变化时，重新核实来源、兼容性、许可、完整性和适用公告。2026-12-05 的查询结论仅覆盖当日数据库及相应版本。编辑器、插件、venv、wheel 和私有配置均留在开发机。

## 离线重建、导出与引擎核对

以下命令各启动一个独立 Blender 进程，依次建模、重开并导出、生成双视角预览。输出写到新的仓外目录。重建后比对 `exports/*.glb` 与验收记录的 SHA-256。[试件导出参数与散列](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/reopen_export.json)

```powershell
$replay = Join-Path (Join-Path $art 'tests') ([guid]::NewGuid().ToString('N'))
foreach ($step in 'build','check','preview') {
    & $blender --background --factory-startup --offline-mode --disable-autoexec -t 8 --python-exit-code 5 --python "$art/scripts/specimens.py" -- $step --root $replay
    if ($LASTEXITCODE -ne 0) { throw "Blender $step failed" }
}
Get-FileHash -Algorithm SHA256 "$replay/exports/*.glb"
```

1. **尺度与前向。** 1 格＝1 世界单位，模型根原点落在地面，应用旋转和缩放。Blender +Y 局部前向映射至 Godot −Z，Godot +Y 向上，XZ 为战斗平面。用非对称锥尖识别前向，用接合面四角检查黑白分件。
2. **导出。** 保留稳定的根、网格及材质名。选择资产根和相关子网格，以 GLB、+Y Up 导出基础 PBR 与法线。本批静态试件关闭动画、相机、灯光及未用 UV。重开 .blend 检查分件、尺度、法线和材质，再对照导出哈希。
3. **导入与包装。** 把审查过的 GLB 放入工程资产目录，保留对应 .import 的 `nodes/root_scale=1.0`。从包装场景按 `res://` 实例化 PackedScene，场景中设置摆位、光照与相机。P2-A 留有三试件的隔离场景和真实图形运行检查。从干净工作副本的工程根目录执行下列命令。退出码为 0 且日志末行显示 0 项失败时，打开输出 PNG 核画面。[包装场景](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_a/inspection.tscn) · [检查脚本](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_a/check_import.gd)

   ```powershell
   $frame = Join-Path $env:TEMP ('p2a-' + [guid]::NewGuid().ToString('N') + '.png')
   & $godot --headless --path . --import
   if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
   & $godot --path . --resolution 1920x1080 --script res://scenes/visual_tests/p2_a/check_import.gd -- $frame
   if ($LASTEXITCODE -ne 0) { throw 'Godot render check failed' }
   ```

后续正式资产沿用美术规范的资产编号、工作包和验收状态，分别登记源文件及版本、导出散列、引擎路径、制作责任、权利依据和对应证据。技术回读、用户视觉验收、固定远程提交复核各记实际结果。字体候选与音频格式见资源记录，正式音乐逐曲按 D09 核权。D02 设备及性能目标见批次归档，RVT-01～06 随正式场景实测。[资源记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/resources.md) · [批次路线](ROADMAP.md)

## P2-D 原生几何特效的复现与交付

正式 P5-D 从会话的真实事件调用同一方格遮罩、分层模型和 MultiMesh 碎片。战场短效果受每会话池和触发间隔约束。死亡、P-01～03 传输和终局有独立表现，离房或清理会话时释放。终局从实际根净化回执绘制感染依赖图，并沿用 PANDA CORE 模型的分层材质接口。正式运行截图和原生采样见 [Wave 2 证据](evidence/p5-wave2/README.md)。

AS-S01 由空间 Shader 和实例遮罩脚本实现。运动模型以局部坐标采样，固定门禁副本可用世界坐标，每个网格实例接收自己的方格消隐进度。复位恢复原材质引用和可见性。AS-S08 提供共用哑光碎片材质。FX-A 每个事件建立一个 MultiMesh，复用同一立方体网格。驱动按事件持续时间计算进度，将实际轨迹段或当前起止点传给碎片实例。确定性种子用于复看同一相位，完成、取消及重置均释放该事件占用的实例。运行资源由工程编写，沿用已获验收的 P2-B 房间、P2-C 模型和弹丸。[共享资源](../assets/effects/p2_d/) · [展示驱动及检查脚本](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_d)

在 Godot 4.7.2 干净导入工程后，独立运行 `res://scenes/visual_tests/p2_d/inspection.tscn`。重采时使用空的仓外输出目录，在 1920×1080、4× MSAA 的战斗视口依 60 Hz 采样无损 PNG。原速和 ¼× 的模拟步长分别为 1/60 秒和 1/240 秒。用原 PNG 核像素和关键帧，再用已有 FFmpeg、Pillow 生成验收成片。入库材料包含可运行资源、脚本、去除私有路径的测量、选定截图及编码成片。逐帧原图、私有日志和工具本体留在本地。[运行与重采命令](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/FIRST_LOOK.md) · [最终媒体核对](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/final/media.json) · [正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/ARCHIVE.md)

## P2-E.1 房型与敌弹尺寸复现

在 Godot 4.7.2 中用 F6 打开[四房查看入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/inspection.tscn)，1～4 换房，Tab 切换近墙、边角和三弹运动布局。另用 F6 打开[XL 有限混合试件](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/mixed.tscn)，空格暂停。两个入口均直接引用 P2-B 的环境及 P2-C 的真实资产。

黑球直径取 [sphere.tscn](../assets/models/p2_c/sphere.tscn) 中主体实例的世界顶点包络。将 Y/N 共用的 [SphereMesh](../assets/projectiles/p2_c/shot_sphere.tres) 同时设为半径 0.4425、高度 0.885，保留节点的单位缩放及原有细分。每种弹的 Body 与 Halo 复用同一网格，外晕相对尺度由 Y/N 包装控制。以主体世界顶点核对 0.75D；在空间、色差及遮挡测量中单独计算实体与外晕。P2-D 抵消展示的球面接触偏移由主体网格半径取得。

旧版为 P2-C R2 资源及 E.1 首轮取证，R1 的新旧比较使用相同观察条件、视口、轨迹和显示时间。真实接触样位随半径更新，历史中心距另标诊断条件。保留首轮图像与检测原件，R1 结果置于独立目录。相机、资源测量、运行与复审入口见[本批归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/ARCHIVE.md)。

## P2-E.2 · PANDA CORE 首轮本地试制

AS-C05 使用 Blender 5.3 的离线 Python 路线。仓外美术根下保存 `scripts/panda_core_v1.py`（SHA-256 `4b4ce8ad5c9108d57d0b993bb8eba542738e8d8d1ac64fb83bd89f97da44829d`）、`source/p2-e2-first/panda_core.blend`（`56302ec51116e33d998831d4c58ced92b41ff634c76fcc9cea6a19488b22c31c`）及 `exports/p2-e2-first/panda_core.glb`。用下例在新的美术工作根重建。建模与重新打开源文件导出各用一个进程；两步前将同版生成脚本置于工作根的 scripts 目录。GLB 导出启用 +Y 向上、法线及材质，不带外部纹理、灯光、相机或动画。

```powershell
foreach ($step in 'build','export') {
    & $blender --background --factory-startup --offline-mode --disable-autoexec --python (Join-Path $art 'scripts/panda_core_v1.py') -- $step $art
    if ($LASTEXITCODE -ne 0) { throw "Blender $step failed" }
}
```

首轮四格运行件（历史版本）与首轮仓外导出 SHA-256 一致，均为 `0216ed58c45fe4c0a689913747780731eedb06aba838eb7be63701aa37e69986`。Godot 包装在地面原点应用分层材质、独立香尖、遮罩及非物理参考标记。独立战场查看器加载既有 XL、CLEANER、普通球敌、三弹与 P2-D 的 Transfer，通过外部参数取样各姿态。正式机位、近景和诊断样片分别留证；3.6 格诊断仅缩放采集副本的 Model 节点。引擎、绘制尺寸、脚本与重采步骤见[首轮送验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/FIRST_LOOK.md)。

## P2-E.2-R1 · AS-C05 三格版本

仓外 `scripts/panda_core_r1.py` 校验并打开首轮 `source/p2-e2-first/panda_core.blend`，绕同一地面原点将五个顶层分组设为 0.75；另存至 `source/p2-e2-r1/panda_core.blend`，由另一个 Blender 进程重开并导出到 `exports/p2-e2-r1/panda_core.glb`。沿用上节 Blender 离线命令、build／export 两步及 GLB 导出选项，脚本名改为 panda_core_r1.py；工作根中须有首轮源。可编辑版本与脚本保存在仓外。

| 文件 | SHA-256 |
| --- | --- |
| R1 生成脚本 | `8cf1adeea18bb9401760ee19a1dfd6cbcbadf3798a7e4a5ba0d4d2c39836f7a8` |
| R1 .blend | `bea75449138feec890c3f23a0a98846c69f2762fd028f81f23ce4d8fdb75abf5` |
| R1 仓外导出及工程 `assets/boss/panda_core.glb` | `d1a8ddf6bbf57acfa0d8ad285ab6dbcbdc2de6ebce0acfc01210eb11a3b9838f` |

Godot 包装同步设置保护罩中心与半径、受击参考点和独立飞行平面上的试件前伸。III 的两处静态顶点错位和裂纹在球核专用材质中完成。首轮技术记录及启动副本保留原版。R1 在相同 XL 下实拍新旧尺寸、旧材质 3 格控制、增强失稳、三香和后方遮挡。[运行与重采](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/r1/REVIEW.md)

2026-12-05 最终归档采用上表 R1 GLB 及 Godot 包装。可编辑模型和建模脚本按既有美术工作根保存，仓内保留运行资产、导出参数、文件散列、场景与检测脚本。首轮四格和 3.6 格对照仍可按首轮记录查看。[AS-C05 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/ARCHIVE.md)

## P2-E.3 · 感染地面与预设事件

每个区域使用程序化网格。在 XZ 平面以整数格心到区域中心的距离生成原始成员，以仍受感染的成员构造 1×1 四边形，高出原地板 0.006 格。三类地面共用空间 Shader 与材质，由实例参数选择纹样。碎片沿用 P2-D 的几何与材质，每区以一个 MultiMesh 管理最多八枚。单菱形和双层菱形与区域锚点同位，S 的外圈只在活动时脉动。[区域资产](../assets/infection/region.gd) · [地面材质](../assets/infection/ground.gdshader)

按 F6 运行感染查看器。外部预设驱动完整净化圆、格心及锚点状态、沿配置边的贴地传输与源头回染。在同一释放时刻取地面结果，再取淡出的圆及沿边移动的碎片，避免以装饰效果的播放进度判断格子是否净化。近地短片与 P2-D 的空中保护传输分别复核。采集使用归档的四房机位及原有战斗实体，1080p、Vulkan Forward+、4× MSAA。逐帧以 60 Hz 采样并以 60 fps 编码，核对完整解码帧数。复现命令、原像素对照及原速影片见送验记录。[场景](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/infection/inspection.tscn) · [采集与复现](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/FIRST_LOOK.md) · [验收与边界](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/ARCHIVE.md)

## P2-E.4 · 功能实体与供能范围

AS-F01～06 采用工程内可编辑的 Godot 程序化几何。模型共用浅色面板、石墨灰基座及功能标识材质，通过类型配置组合薄板、切角平台、快照堆栈、八面体、六段圆柱或方向平台。外部状态和事件时钟控制活动分件；单一完整度参数驱动六段。紧凑 CP-03 复用快照模型，按实际安装后的世界包络核对三格通路。文件污染复用 E.3 材质，离场与抵达复用 P2-D 的网格遮罩、抽离、传输与重组。[模型与共用几何](../assets/functions/) · [布局与事件脚本](../scenes/visual_tests/p2_e/functions/)

R5 的 AS-S07 矩形采用贴地薄层、低透明淡青绿填充与内收直边，四个局部接收标记跟随 CLEANER。用同一 M 房机位比较供能区与 E.3 灰蓝惯性纹样。取样覆盖矩形内外、四条边与角点，以及守护结束撤销。正式能量与任务结算留待相应玩法阶段。[连续供能试件](../scenes/visual_tests/p2_e/functions/supply.gd) · [状态样片](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/supply-states.png)

按 F6 打开功能实体查看器，数字键 1～9 切换场景，方向键逐状态查看，空格暂停，R 重播，Esc 复位。运行 `check_models.gd`、`check_stage.gd`、`check_layout.gd` 可分别重核实际网格、事件及空间。用 `capture.gd` 在 1920×1080、Forward+、4× MSAA 下生成原始帧，然后用 `review_functions.py` 输出原像素裁片、六段 60 fps 影片及解码记录。私有逐帧输出、工具安装与本机工作副本留在本地。[查看器](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/functions/inspection.tscn) · [采集参数](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/FIRST_LOOK.md) · [整理工具](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p2_e/review_functions.py) · [验收与复审入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/ARCHIVE.md)

## P2-E.5 · 九房配置与代表性组合

九张战斗房卡复用 E.1 房型和相机、P2-C 实体、DEC-109 弹丸、P2-D 效果、E.2 Boss、E.3 感染区域及 E.4 功能结构。连接走廊与安全空间共五处，采用各自的诊断取景。布局脚本按配置挂接资源，外部事件时钟驱动教学、感染、保护、守护与 Boss 片段。实际传输起点、受护对象及恢复可攻击材质分别按房卡核对。正式部署、参考站位和人工相交在同一机位逐对象显隐，帧差计数包含抗锯齿与阴影。[房卡](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/composition/cards.gd) · [空间构建](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/composition/space.gd) · [试件与采集](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/composition/FIRST_LOOK.md)

按 F6 启动组合查看器。1～9 选战斗房，Tab 选连接空间，空格切换暂停，R 重播，Esc 重置。公开工程副本实测保留冻结配置。四份 `check_*.gd` 分别检查房卡及空间、组合事件、Boss 与遮挡、查看器操作。以 1920×1080、Forward+、4× MSAA 取原图和 60 Hz 采样帧，分别整理原像素画面、配对遮挡差异及 60 fps 影片，完整解码并核对源帧。公开证据保留 43 件送验原件，未打包的原始采集序列及本机快捷启动脚本按既有规范留在本地。[查看器](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/composition/inspection.tscn) · [证据整理](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p2_e/review_composition.py) · [配对](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p2_e/composition_probes.py) · [影片](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p2_e/composition_media.py) · [正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/composition/ARCHIVE.md)

## P2-E.6 · 按固定版本重验

从正式 Git 仓库运行下例。需要本机可执行的 Godot 4.7.2、Python、Git 和 Vulkan 图形设备。回归工具从 E.5 固定提交导出运行树及公开工程配置，在新的工作目录建立 Godot 缓存和用户目录，再运行查看器与专项。每项原始控制台输出及引擎日志都保存在本机 `build/` 下；命令中的输出路径单独保存本次结果。现行发布的模型、材质、Shader、场景和用户验收原件均按阶段索引追溯。[回归工具](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p2_e/review_phase.py) · [资产及仓外源核对](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/phase/ASSETS.md) · [阶段复审入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md)

```powershell
python tools/p2_e/review_phase.py --godot godot --output build/e6-local-regression.json
```

E.6 阶段综合归档基线为 [1e2497c73dec7cf669f8b125503c1c05658010b1](https://github.com/FreeGiv1ng/NieR-Panda/commit/1e2497c73dec7cf669f8b125503c1c05658010b1)。ChatGPT 已独立核对 E.5、E.6 固定文件树与回归记录，工程实测、用户艺术验收和固定版本复审的范围见[阶段矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md)。

## P2-F 综合试件的复现与证据

Windows 在工程根双击 [P2-F-Review.cmd](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/P2-F-Review.cmd)。菜单 1 打开 XL 弹幕及 PANDA CORE，2 打开并发特效，3 打开物理鼠标与窗口诊断，4 打开单轨试听。按键、原速观看时刻和最终人工结论见[用户验收单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/USER_REVIEW.md)。视觉比较使用同一机位、事件时刻与冻结资产；g0 保留全部特效，g1/g2 仅用于观察削减装饰后的差异。

帧时间以原始整数微秒按最近秩取百分位数，再与门槛比较。首轮与 R1 分别保留逐试次配置、原始间隔、异常排除依据及背景观测。F.6 的归档核对与前两轮采样分别见[F.6 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/ARCHIVE.md)、[首轮性能](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/PERFORMANCE.md)、[R1 报告](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/r1/REPORT.md)。本批音源为项目原创的 P2F-SINE-01，三首正式音乐的许可与试听按曲登记。[音频技术记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/audio/FIRST_LOOK.md)
