# P3-A 资产与依赖核对

P2 资产基线为 `179aabf07e2377d2dc8e31219a9c37fba470a415`。完整 `assets/` 树为 `ddc4bd6a802a91f5bf94eb60918501f5e8d3c395`，含 56 个文件。可在 P3-A 固定提交和 P2 基线分别运行 `git rev-parse HEAD:assets` 核对树对象。各文件的实测输入 SHA-256 随[干净工程清单](checks/source-sha256.json)保存。

| 资源 | P3-A 实际用途 |
| --- | --- |
| `assets/models/p2_c/cleaner.tscn` 及同目录 GLB | 正式房间直接实例化。地面根点、−Z 前向和 Center / Forward / Muzzle 原样使用。其余普通敌人模型族保留供后续战斗接入。 |
| `assets/models/visual_tests/p2_a/cube.glb` | 沿用 0.02 倒角单位墙网格；房间实例构造环墙时共用该网格。 |
| `scenes/visual_tests/p2_b/materials/` | 沿用地板和红斜纹门禁着色器，保留原资源路径。 |
| `assets/projectiles/p2_c/`、`assets/boss/` | 冻结的弹丸和 Boss 资源留在历史查看器与公开资产树内。正式入口不会生成这些实体。 |
| `assets/effects/p2_d/`、`assets/infection/`、`assets/functions/` | 继承 P2 已验素材，留待对应能力、感染、任务和视听批次接入。 |

P2-B 的 `room.gd` 原来同时构建房间、门禁可见性和诊断量块。正式工程将共用的地板、灯光、相机、墙块和底座迁入 `scenes/world/room_shell.tscn` 与 `scripts/world/room_shell.gd`。旧的 `room.tscn` 和 `room.gd` 在原路径继承该场景和脚本，并为 P2 查看器保留诊断量块和切门显示接口。P2-E 的 `room_profiles.gd` 仍服务于原查看器。正式房间从自己的房卡读取连接端；R1 等房间在无步行连接侧建完整墙，省去该侧门槛。材质、镜头和灯光的来源保持单一。

本次没有引入第三方模型、字体、音轨、插件或游戏框架。截图由本次工程在 D02 上生成。检查工具依赖 Python 标准库，真实窗口取图另外使用开发机已有 Pillow 与 NVIDIA 监测工具；这些工具及其安装包留在仓外。[P2 许可及源资产管理](../../ART_PIPELINE.md) · [技术验收](README.md)
