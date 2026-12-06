# P2-E 阶段综合验收与复审入口

2026-12-06。E.1～E.5 的用户艺术验收已齐，五个批次均有独立正式归档。E.1～E.6 固定提交均已通过 ChatGPT 独立复审。E.6 以 E.5 正式提交为输入，核对工程继承、干净导入、各查看器与历史证据。E.6 已获接受为阶段综合归档基线。下表中的工程测试是各批当时的 Codex 实测，本次重新执行的项目另列于后文。[冻结基线与资产清单](phase/ASSETS.md) · [风险、RVT 与 P2-F 交接](phase/RISKS_AND_HANDOFF.md)

## 批次验收矩阵

| 批次、归档及决策 | 工程资源与可运行入口（Godot 打开场景后按 F6） | 该批 Codex 实测 | 用户实际观看 | ChatGPT 材料审阅 | 固定提交独立复审及遗留 |
| --- | --- | --- | --- | --- | --- |
| [E.1 四房与敌弹 R1](ARCHIVE.md) · DEC-105、106、108、109 | [参数化房型](../../../scenes/visual_tests/p2_e/room_profiles.gd)、[共享球体](../../../assets/projectiles/p2_c/shot_sphere.tres)；[四房查看器](../../../scenes/visual_tests/p2_e/inspection.tscn)、[XL 有限混合](../../../scenes/visual_tests/p2_e/mixed.tscn) | C/D 19 项、E.1 11 项；实际网格、投影、贴墙及同轨迹原速试件。[实体尺度](r1/asset-check.json) · [四房](r1/rooms/regression.json) | 首轮构图、XL 尺度与近墙通过。R1 的 75% 尺度由用户授权，R1 画面由 Codex 实测。 | 首轮通过，所附 motion 图只支持静态判断。 | **通过**。独立复算两版各 72 帧主体相交对数。P2-F 复验弹幕密度和白墙，P3 复验合法碰撞。 |
| [E.2 PANDA CORE](boss/ARCHIVE.md) · DEC-074、109、110 | [三格模型](../../../assets/boss/panda_core.glb)、[包装](../../../assets/boss/panda_core.tscn)、[三香扫描](../../../scenes/visual_tests/p2_e/boss/scan.gd)；[XL Boss 查看器](../../../scenes/visual_tests/p2_e/boss/inspection.tscn) | R1 有 18 项回归、78 项 GPU 舞台检查，核对 29 个表面及 6,301 个顶点。[回归](boss/r1/regression.json) · [五态与几何](boss/r1/stage.json) | 首轮接受主体造型、保护、B05 和后方盲区；R1 实看接受三格与增强 III。 | 首轮提出修订，R1 复核通过；复算 285 个差异像素并完整解码 B05 的 204 帧。 | **通过**。1.50 格为诊断半径；高密失稳及锁线留 P2-F，后方合法移动留 P3。 |
| [E.3 感染与净化](infection/ARCHIVE.md) · DEC-070、076、111 | [感染区域](../../../assets/infection/region.gd)、[模板及房间依赖](../../../scenes/visual_tests/p2_e/infection/presets.gd)；[感染查看器](../../../scenes/visual_tests/p2_e/infection/inspection.tscn) | 几何 44、状态 49、查看器 57 项，干净回归 21 项。[几何](infection/geometry.json) · [状态](infection/state.json) · [回归](infection/regression.json) | 材质、锚点与源、逐格与整区、递归与回染、Boss 同场五项通过。 | 通过。复算五模板、13 区 225 格与源边关系，完整解码 582 帧。 | **通过**。固定版本再次完整解码 582 帧。P2-F 复验贴地传输、远处停源和惯性地面上的 N 弹。 |
| [E.4 六类功能实体](functions/ARCHIVE.md) · DEC-112 | [共享功能模型](../../../assets/functions/entity.gd)、[布局](../../../scenes/visual_tests/p2_e/functions/layout.gd)、[供能矩形](../../../scenes/visual_tests/p2_e/functions/supply.gd)；[功能查看器](../../../scenes/visual_tests/p2_e/functions/inspection.tscn) | 模型 115、状态 109、布局 114 项，干净回归 25 项。[布局](functions/layout.json) · [回归](functions/regression.json) | 五项通过，含 F 与扩展、六段守护、单向传输与空间遮挡。 | 通过。核验六片哈希并完整解码 1,587 帧。 | **通过**。37 件原件对应固定 blob，33 件字节一致、4 件仅换行不同；独立复算通路退距及供能面积。满血保留、CP-03、六段及供能标记留 P2-F。 |
| [E.5 九房空间组合](composition/ARCHIVE.md) · DEC-108～113 | [九房卡](../../../scenes/visual_tests/p2_e/composition/cards.gd)、[空间](../../../scenes/visual_tests/p2_e/composition/space.gd)、[事件](../../../scenes/visual_tests/p2_e/composition/events.gd)；[十四空间查看器](../../../scenes/visual_tests/p2_e/composition/inspection.tscn) | 布局 472、事件 71、Boss 与遮挡 253、查看器 226 项，工程回归 31 项。[逐房测量](composition/layout.json) · [回归](composition/regression.json) | 九房、病毒网络、R5 守护、Boss 战场、连接空间五项通过，无须 R1。 | 通过。解压 43 件送验包，复算九房及感染集合，完整解码四片 1,251 帧并审阅 24 个关键时刻。 | **通过**。43 件对应固定 blob，四片完整解码，七个 B03 时刻复算一致。P2-F 复验高密叠加和远距信号；P3 复验真实移动与危险。STORY 的 CP-01/P-01、R6 的 P-03 为示意安装位置。 |

E.5 的九房净面积为 3,593 平方格。R4 仅保护 N01，R6 仅保护 S-V01。R5 使用正式黑色长方体 N01，六段守护节点和 12×6 连续供能区同时显示。连接空间保留三格主通路、修复侧舱、紧凑 CP-03 与单向抵达标记。各片段按外部时钟切换事件，正式任务、九房连续游玩、AI、受击、存档及区域加载仍由后续批次接入。[九房组合原件](composition/FIRST_LOOK.md) · [正式房卡](../../LEVEL_DESIGN.md)

## 正式提交及历史原件

下表从上至下是实际的单父提交链。E.1 的唯一父提交为 [P2-D 88aedfc13d9c575946beecfa29f545acfca1da6e](https://github.com/FreeGiv1ng/NieR-Panda/commit/88aedfc13d9c575946beecfa29f545acfca1da6e)，其后每行的父提交都是上一行。变更路径统计包含当批文档与证据。

| 批次 | 正式提交 | 变更路径 | 本批原始证据 blob | 当时运行文件 |
| --- | --- | ---: | ---: | ---: |
| E.1 | [dde97ca900a9733c5ef41a96f514feb0445c4b1f](https://github.com/FreeGiv1ng/NieR-Panda/commit/dde97ca900a9733c5ef41a96f514feb0445c4b1f) | 87 | 46 | 108 |
| E.2 | [b87d9a6905d10149e7090b3e7ad5e27513a5fe8b](https://github.com/FreeGiv1ng/NieR-Panda/commit/b87d9a6905d10149e7090b3e7ad5e27513a5fe8b) | 79 | 42 | 132 |
| E.3 | [095f7fc93b6ed8279debe5ba6e27017bca079527](https://github.com/FreeGiv1ng/NieR-Panda/commit/095f7fc93b6ed8279debe5ba6e27017bca079527) | 56 | 26 | 152 |
| E.4 | [ac1256f393e3428952bc35eff481106732f31fa4](https://github.com/FreeGiv1ng/NieR-Panda/commit/ac1256f393e3428952bc35eff481106732f31fa4) | 69 | 37 | 175 |
| E.5 | [861605169e832e5f0d4b4a63a4f570442d0046d7](https://github.com/FreeGiv1ng/NieR-Panda/commit/861605169e832e5f0d4b4a63a4f570442d0046d7) | 85 | 43 | 206 |

本轮逐批用 `git rev-list --parents` 和 `git ls-tree -r` 比对该提交与 E.5 的树。五批共 **194 件历史原始证据**在 E.5 的路径与 blob 均相同。统计范围为各自证据目录，排除允许补记的 ARCHIVE.md 和引擎忽略标记。E.1～E.4 的归档入口有后续复审补记。各批当时在 `assets/`、`scenes/`、`main.tscn` 和 `project.godot` 下的已归档文件在 E.5 均仍对应原 blob。各行运行文件数为累积快照。[按提交核对结果](phase/history.json)

## E.6 本次工程回归

Codex 从 E.5 固定提交导出 206 个运行文件，使用正式 `project.godot`、新的工程缓存和独立用户目录。只在测试副本附入 E.6 资源及交互探针。Godot 4.7.2 在 RTX 5060 Laptop 上实际执行 **38/38 项**，其中 29 项 Vulkan/Forward+、9 项 headless。各项均正常退出，未出现非预期错误、警告或退出泄漏提示。测试前后 206 个固定运行文件的 SHA-256 均一致。[本次逐项参数、模式与结果](phase/regression.json) · [可复跑的回归工具](../../../tools/p2_e/review_phase.py)

| 检查范围 | 本次执行及结果 |
| --- | --- |
| 重新导入、Main、P2-A～D | 从空缓存导入，并单独复验第二次导入。Main 与 A、B、C、D 查看器均以 Vulkan 启动。另查 A 的模型导入、B 的房间／内容矩形与输入、C 的模型／贴墙／图库控制及共享弹丸、D 的事件、CLEANER 清理、共享特效和显示控制。 |
| E.1 四房与有限混合 | 四房及 XL 混合均实际启动。切房、切机位、实体布局与运动暂停由既有检查覆盖。新增探针核实混合场中 22 枚弹体、暂停保持、恢复后的中心位移、完整周期复位及场景释放。 |
| E.2 Boss | XL 查看器实际启动。模型、五态、视图切换、取消和复位，以及三香多方向锁线、三轮发射及重播均执行对应专项。本轮舞台以 headless 执行 74 项，B05 扫描另以 Vulkan 执行；矩阵中的 78 项来自 R1 的 GPU 舞台。 |
| E.3 感染、E.4 功能实体 | 两个查看器均以 Vulkan 启动。重跑模板／感染状态和查看器切换，功能模型、状态及布局；重复取消和重播检查节点数、初始显示与材质恢复。 |
| E.5 九房及连接空间 | Vulkan 查看器与布局、事件、Boss 组合、交互四项专项通过，分别覆盖 472、71、253、226 项。含 14 处空间切换、事件定位、暂停、重播、显隐和复位。重新生成的四份 JSON 与 E.5 固定提交逐键值相同。 |
| 资源引用与清理 | Godot 实际加载 `assets/`、`scenes/` 与主场景中可枚举的 119 项资源，核查 48 条引擎报告的依赖。静态资源图和运行时枚举使用不同口径。退出日志与专项释放检查均有记录。长期资源回收和帧时间分布留至压力批次。[资源与交互探针](../../../tools/p2_e/check_phase_controls.gd) |

本轮重跑的是入口、资源、几何、交互和事件专项。艺术结论沿用对应用户实看，图像及原速媒体沿用各批原件。A 部分重新完整解码 E.5 四段媒体，B 部分使用既有画面解释空间与风险。上述 Vulkan 启动和专项渲染只证明此版本的运行与检测结果。高密叠加的主观可读性、实机完整流程及正式性能仍待相应阶段验收。

## 2026-12-06 · 最终固定提交复审与交接

E.5 固定提交 [861605169e832e5f0d4b4a63a4f570442d0046d7](https://github.com/FreeGiv1ng/NieR-Panda/commit/861605169e832e5f0d4b4a63a4f570442d0046d7) 通过，零阻塞、零必要修订，无须 R1。逐项结论、43 件文件核对与四片解码记录见[组合归档](composition/ARCHIVE.md)。

E.6 固定提交 [1e2497c73dec7cf669f8b125503c1c05658010b1](https://github.com/FreeGiv1ng/NieR-Panda/commit/1e2497c73dec7cf669f8b125503c1c05658010b1) 的唯一父提交为 `861605169e832e5f0d4b4a63a4f570442d0046d7`。ChatGPT 确认 13 个变更路径符合阶段归档范围，E.1～E.6 连续单父，五批验收来源区分正确。通过各批完整 Git 文件树核对，194 件历史证据在 E.5 与 E.6 中路径、blob 均一致，206 件正式运行文件也全部一致。独立核对 11 个组合目录文件及 25 个直接跨目录共享依赖，均存在且未改变。

38 项 Codex 回归记录完整，29 项 Vulkan、9 项 headless，无失败记录。E.5 四份重跑报告与原始报告 SHA-256 一致。RVT 覆盖与后续责任均获确认。当时的归档仍将 P2-D 原复审结论列为待补记。此次独立复审未重跑 Godot 或 Blender，未访问仓外 Blender 可编辑源，也未完成全部 61 个静态可达文件的独立递归读取，完整资源图计数部分依据 Codex 记录。未重新解码全部历史媒体。E.5 四片已在同轮 E.5 固定版本复审中独立解码一次。**E.6 固定提交独立复审通过，零阻塞项、零必要修订项。接受该提交为 P2-E 阶段综合归档基线。P2-E 全阶段独立复审完成。**

2026-12-06 据用户确认补记。P2-D 固定提交 `88aedfc13d9c575946beecfa29f545acfca1da6e` 于 2026-12-05 UTC 通过 ChatGPT 独立复审，无必改项。P2-F 已获授权完成 F.1～F.5 首轮验证及本地送验，F.6 待用户实看与 ChatGPT 材料复核。P2 仍进行中。P3 的移动、碰撞与公平性及 P6-C 的完整流程性能仍归各自阶段。[P2-D 归档](../p2-d/ARCHIVE.md) · [RVT 与风险](phase/RISKS_AND_HANDOFF.md)

2026-12-06 后续状态补记。P2-F 首轮独立材料复核已完成，用户按 DEC-114 接受 R1 在当前视觉原型上的帧时间风险。E.1～E.6 固定复审结论继续沿用。F.6 归档准备的现行条件见 [P2-F 验收矩阵](../p2-f/RVT.md#f6-准入状态)。

2026-12-06 F.6 归档时，用户确认 V、M、A 共 19 项通过。P2 主体工作完成，F.6 固定提交独立复审待执行。[P2 全阶段索引](../p2/ARCHIVE.md)
