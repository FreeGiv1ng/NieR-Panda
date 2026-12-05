# P2-C 主体与敌人模型 · 首轮制作记录

2026-12-05。WB-03、WB-04 首轮提交用户审看。四份 GLB 均已在独立 Godot 进程中真实导入。下表尺寸为 Godot 局部 **宽 X × 高 Y × 长 Z**，单位为地板格。五个包装的地面根位于 XZ 包络中心；旋转与缩放已应用，Blender 局部 +Y 前向映射至 Godot −Z。尺寸属于本轮试制参数。用户艺术验收待定。

| 资产及适用对象 | 运行包装 | 尺寸 | Godot 渲染顶点 / 三角面（基础网格） |
| --- | --- | --- | --- |
| AS-C01 · CLEANER | [cleaner.tscn](../../../../assets/models/p2_c/cleaner.tscn) | 0.94 × 0.24 × 0.98 | 440 / 188 |
| AS-C02 · N01、N04 | [block_black.tscn](../../../../assets/models/p2_c/block_black.tscn) | 0.82 × 0.64 × 1.25 | 40 / 18 |
| AS-C02 · N04-S | [block_shield.tscn](../../../../assets/models/p2_c/block_shield.tscn) | 0.82 × 0.64 × 1.25 | 40 / 18，与 N01、N04 共用网格 |
| AS-C03 · N02、N03、N03-R | [cylinder.tscn](../../../../assets/models/p2_c/cylinder.tscn) | 1.00 × 0.77 × 1.00 | 192 / 188 |
| AS-C04 · S-V01、S-V02 | [sphere.tscn](../../../../assets/models/p2_c/sphere.tscn) | 1.18 × 1.18 × 1.18 | 762 / 1520 |

![CLEANER 顶部、前斜、正面、侧面的 Blender 实渲图](cleaner-four-views.png)

## 几何、分件与验证

- **CLEANER**。深灰纵梁、两片深色翼底、鼻部外壳与两片浅色切面翼壳构成六个独立闭合网格。浅壳 PorcelainShell、内构 GraphiteChassis 均为自制常量 PBR。顶部可见前端窄尖与后部裸露纵梁，侧面可见翼底和机体厚度。包装中的 Center (0, 0.12, 0)、Forward (0, 0.12, −0.49)、Muzzle (0, 0.12, −0.505) 仅作空间定位。实体、受伤及擦弹参考范围由展示场景另行对照。
- **黑白组合体**。BlockBody 与 PyramidFront 用同一份 GLB。两个闭合体仅在共用端面接触。两件各自的四个端面角点精确重合，Godot 坐标为 X=±0.41、Y=0 或 0.64、Z=−0.105；锥尖为 (0, 0.32, −0.625)。N01/N04 的两件为 CarbonBlack。N04-S 包装单独对 PyramidFront 指定 ShieldPorcelain，黑部保持 CarbonBlack。此记录供 D03 后续裁决查阅，黑白交界、同刻接触和体内弹仍属 P3-C。
- **圆柱与球**。圆柱有 48 个侧壁面，端面取平法线。Godot 实读 96 个侧壁径向单位法线。球形核心使用 40 经向分段与 20 纬向环设置，连续平滑法线。两者共享 CarbonBlack 的 PBR 参数。
- **复验**。Blender 分别重新打开四份 .blend。检查根与网格为恒等变换、闭合流形、绕序一致、面面积与有向体积为正；每个重导 GLB 与初始导出逐字节相同，四份文件自包含。Godot 独立运行进一步读取五个包装的几何包络、材质和单位法线。两类变体的锥尖和端面角点均通过。可用 Godot 4.7.2 执行 `--headless --path . --script res://scenes/visual_tests/p2_c/check_models.gd`。[源网格与导出 SHA-256](models.json) · [Godot 实读统计](imported-models.json) · [检查脚本](../../../../scenes/visual_tests/p2_c/check_models.gd)

## 编辑源与权利依据

本轮全部几何顶点布局、分件、材质参数、包装与预览均在项目内原创。CLEANER 用截面与三角翼轮廓生成，组合体用真实角点与端面生成，圆柱和球由 Blender 原生几何生成并设置法线。GLB 仅含网格和常量材质，未使用外部模型、贴图、品牌图形或第三方预制素材。四视图由重开的 CLEANER 源文件离线 Cycles 渲染，按原图像素拼版。

仓外美术根为与正式工程同级的 `NieR-Panda-Art/`。维护者可用 `scripts/p2_c_models_v1.py` 的 `build`、`reopen`、`render` 三个步骤，分别传入同一个新目录作为 `--root`，在既有 Blender 5.3.0 工厂设置、离线、禁用自动脚本的背景进程复建。可编辑源位于 `source/p2-c-v1/{cleaner,block,cylinder,sphere}.blend`，原始 GLB 在 `exports/p2-c-v1/`，四视原图在 `previews/p2-c-v1/`，重开副本及技术记录在 `tests/p2-c-v1/`。备份 `backups/p2-c-models-v1.zip` 已解包验证 13 项散列一致，ZIP SHA-256 为 `d8d6b7abdbad553309da1d554c66c772d14e709998b6b1742152391ee07da7b9`。

四份实际运行 GLB 位于 [assets/models/p2_c](../../../../assets/models/p2_c/)，逐件 SHA-256 见 [models.json](models.json)。v1 为首次定稿供试看的版本。后续美术修改和用户结论跟随本批验收记录更新。
