# NieR:Panda 开发路线图

**2026-12-14 · P0～P7 全部完成。[v1.0.0 Windows x64](https://github.com/FreeGiv1ng/NieR-Panda/releases/tag/v1.0.0) 已正式发布，项目结项。** [四区对照与试玩](evidence/p6-env/README.md) · [P6 原报告](evidence/p6/ARCHIVE.md) · [性能裁决](DECISIONS.md#dec-136) · [P5 结项](evidence/p5/ARCHIVE.md)

截至 2026-12-06，P0、P1 均已完成。P1.1～P1.4 对应 v0.1～v0.4，P1.V 对应 v0.5，P1.5 九房与流程基线为 v0.6。P1.6 将美术规范及受影响的玩法修订归档为 v0.7。P1.7 的 UI 与音频设计归档为 v0.8。P1.8 完成 GDD v1.0 正式归档，首版制作范围冻结。P2-A 已通过最终远程独立复核。P2-B 的 M 型环境及 68° 相机已通过固定提交独立复审。P2-C 的 CLEANER、三大普通敌人模型族及 R2 弹丸已获用户艺术验收，固定提交已通过 ChatGPT 最终远程独立复审。P2-D 的 M 房代表性特效已获用户首轮艺术验收，固定提交已于 2026-12-05 UTC 通过独立复审，无必改项。P2-E 全批和 P2-F.6 最终固定提交均已通过独立复审，P2 三维视觉原型正式结项。[P2 阶段索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md) · [游戏设计](GDD.md) · [关卡](LEVEL_DESIGN.md) · [美术](ART_DIRECTION.md) · [UI 与音频](UI_AUDIO_DESIGN.md)

## 项目阶段

| 阶段 | 工作主题 | 状态 |
| --- | --- | --- |
| P0 | 环境搭建与 MCP 验收 | 已完成，见[测试日志](TEST_LOG.md) |
| P1 | 游戏策划与 GDD | 已完成。GDD v1.0 独立复审通过，首版制作范围正式冻结。 |
| P2 | 三维视觉原型 | 正式结项。A～F 各批验收及固定提交独立复审通过。F.6 零阻塞项、零必要修订项，最终工程归档基线为 [179aabf07e2377d2dc8e31219a9c37fba470a415](https://github.com/FreeGiv1ng/NieR-Panda/commit/179aabf07e2377d2dc8e31219a9c37fba470a415)。F.3 限 60 时 P95 未达标，用户按 DEC-114 接受 P2 风险。P6-C 按原门槛复验正式负载。[全阶段索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md) · [F.6 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/ARCHIVE.md) · [用户验收单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/USER_REVIEW.md) |
| P3 | 核心玩法实现 | 正式验收完成。FG-Final 固定提交独立复审零阻塞、零必要修订。沿用 DEC-118 限定移交。[阶段总表](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3/README.md) · [复审及验收边界](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/review.md) |
| P4 | 敌人、关卡与 Boss | 阶段验收完成。用户已试玩并接受新版 B05、直接检查点操作及完整主线。用户免除 G-R01、G-Final、H 最后三个提交的额外独立复审，此前完成的独立复审继续有效。[H 整线与验收清单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/README.md) · [G 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/ARCHIVE.md) · [F 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/ARCHIVE.md) · [A 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/ARCHIVE.md) · [B 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/ARCHIVE.md) · [C 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/ARCHIVE.md) · [D 工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/README.md) |
| P5 | 剧情、UI、音效与视觉特效 | 2026-12-13，A～G 正式结项。两波复审结论已核对，P5-W2-01 已修复。用户以先前实玩及本机优化确认 G 合并验收完成。D09、PV-RISK-011 和其余未结风险按用户裁决关闭。[P5 统一归档](evidence/p5/ARCHIVE.md) |
| P6 | 测试与打磨 | 用户指定 [A～E](evidence/p6/ARCHIVE.md) 已验收工程为基线。附加限帧未达标记录保留。按 [DEC-137](DECISIONS.md#dec-137) 追加的 P6-P 四区动态环境已通过用户实际体验验收和 ChatGPT 远程增量复审。 |
| P7 | 正式发行与项目归档 | A～C 完成，用户最终发行验收和 ChatGPT 合并独立复审通过。v1.0.0 已发布，附件回读一致。[项目报告](PROJECT_REPORT.md) · [结项记录](evidence/p7/RELEASE.md) |

## P1 策划进度

| 阶段 | 工作主题 | 状态 |
| --- | --- | --- |
| P1.1 | 游戏定位与核心体验 | 讨论完成，已归档 |
| P1.2 | 世界观与剧情 | 讨论完成，已归档 |
| P1.3 | 核心玩法设计 | P1.3.1 至 P1.3.6 讨论完成，P1.3.7 文档验收通过，已归档 |
| P1.4 | 敌人与 Boss 设计 | P1.4.1 至 P1.4.6 讨论完成，P1.4.7 文档验收通过，已归档 |
| P1.V | 独立玩法可行性验证 | 用户与 ChatGPT 已通过全阶段最终验收，GDD v0.5 已同步至 GitHub main。 |
| P1.5 | 关卡设计 | 设计归档、复审补遗及远程同步已完成，正式运行待测。 |
| P1.6 | 美术与视觉规范 | P1.6.1～10 及 G1～G4 已归档并同步至 GitHub main。P1.6.11-D 独立复审通过，本阶段策划归档完成。 |
| P1.7 | UI 与音频设计 | GDD v0.8 设计归档已同步至 GitHub main，P1.7.13-D 独立复审通过，P1.7 策划归档完成。 |
| P1.8 | GDD 定稿与范围冻结 | P1.8.1～6 已确认，P1.8.7-A～E 已完成。 |

### P1.4 敌人与 Boss 设计

| 子阶段 | 主题 | 状态 |
| --- | --- | --- |
| P1.4.1 | 敌人分类、设计总纲及制作规模 | 讨论完成 |
| P1.4.2 | 普通病毒与基础攻击模式 | 讨论完成 |
| P1.4.3 | 特殊病毒、功能依赖与守护攻击 | 讨论完成 |
| P1.4.4 | 敌人变体、弹幕阵型、组合与生成规则 | 讨论完成 |
| P1.4.5 | 综合战斗与阶段性挑战 | 讨论完成 |
| P1.4.6 | 最终 Boss PANDA CORE | 讨论完成 |
| P1.4.7 | 敌人设计验收与归档 | 18 项文档检查通过，已归档 |

P1.4 交接时提出三种综合战斗原型。P1.5 已确定九房的任务、布局及顺序，游戏验证项目见[测试日志](TEST_LOG.md)，设计修订与历史依据见[决策记录](DECISIONS.md)。

### P1.V 独立玩法可行性验证

独立三维灰盒用于在正式关卡设计前实测手感、机制和连续流程。原型本地仓库保存可复现的实现与证据，正式工程收录确认后的设计结论。正式开发阶段仍按上表单独启动。

| 子阶段 | 实际工作和结果 |
| --- | --- |
| P1.V.0 | 核验 Godot 与编辑器桥接，建立独立工程、Git 及隔离基线。 |
| P1.V.1 | v0.1 验证基础移动、独立瞄射、双投影及 N01。 |
| P1.V.1.1 | v0.1.1 对照四组响应，用户选 B；改善弹丸轮廓、拖尾与有效命中反馈。 |
| P1.V.2 | v0.2 验证共享能量、主动闪避、消弹、净化、擦弹及最小感染区。 |
| P1.V.2.1 | v0.2.1 调整净化与擦弹范围，复验敌弹辨识及分阶段反馈。 |
| P1.V.3 | v0.3 验证四个 Arena、环形与旋转、追击与方向盾、两类感染地面；达成原定最低目标。 |
| P1.V.4 | 原计划可选，经用户授权实际实施。v0.4 完成四房、单代复制、普通绝对保护、节点守护与供能、有限修复及内存检查点。PV4-20 和本阶段获用户与 ChatGPT 验收，功能冻结。 |
| P1.V.5 | 完成六轮实玩汇总和 238 行追溯，三批讨论确认 PF-001～023，PV5-11 通过。P1.V.5.5 归档后，用户与 ChatGPT 完成最终报告审查，确认 PV5-12.01～PV5-12.12、PV5-12 和 P1.V 全阶段通过。 |

P1.V 向 P1.5 移交了 15 项关卡设计输入。原型证据与遗留风险见[验证摘要与完整交接清单](PROTOTYPE_REPORT.md)。

### P1.5 关卡设计

P1.5.1～P1.5.9 的讨论由用户与 ChatGPT 确认。P1.5.10 完成策划文档核对和本地归档，覆盖 T1、T2、R1～R6、B 的学习曲线、区域连接、有限生命资源、主动检查点、PANDA CORE 与结局。局部坐标、攻击时序和时间预算供首轮制作验证。逐项文档核对、115 条可核专项、49 项待核编号的来源边界及待测事项见[测试日志](TEST_LOG.md)。

复审接受 TUT、INF、DEF 的 49 项保留历史编号范围与无编号覆盖表，另有 10 项教学场景缺逐条原文。两处缺口已登记，P1.5 策划归档完成。

GitHub main 的 [P1.5 复审补遗基线](https://github.com/FreeGiv1ng/NieR-Panda/commit/4e5cb45587a11053e63508023cd3814afe8a8124) 已核验。此前日志中的「待推送」记录保留其当日含义。

### P1.6 美术与视觉规范

| 子阶段 | 策划结果 | 状态 |
| --- | --- | --- |
| P1.6.1 | 整体美术定位、功能颜色及原创资产制作边界 | 已确认 |
| P1.6.2 | 真实三维空间层次、战斗地面与场外装饰 | 已确认 |
| P1.6.3 | 四区域共享模块、各区主题及九房范围 | 已确认 |
| P1.6.4 | CLEANER 紧凑三角翼及视觉、逻辑尺寸分离 | 已确认 |
| P1.6.5 | 三大普通敌人模型族与 N04-S 黑白部位 | 已确认 |
| P1.6.5-G1～G4 | 方格房型、连接坐标、感染模板及局部关卡与净化修订 | 专项已确认 |
| P1.6.6 | PANDA CORE 主体、三阶段、真实弹道预警及胜利演出 | 已确认 |
| P1.6.7 | BL 战斗视觉语言 | 已确认 |
| P1.6.8 | IF 感染、功能节点与传输 | 已确认 |
| P1.6.9 | RV 渲染、透视构图、特效与性能验证目标 | 已确认 |
| P1.6.10 | AS 资产职责、生产流程及工作包 | 已确认，资产待制作 |
| P1.6.11 | 一致性审查、文档归档与独立复审 | A～C 完成文档验收与提交。D 已通过 ChatGPT 对远程归档版本的独立复审，无阻塞性设计问题。见[复审记录](TEST_LOG.md)。 |

### P1.7 UI 与音频设计

| 子阶段 | 决定及交付状态 |
| --- | --- |
| P1.7.1～4 | 双界面及信息优先级、玩家 HUD、准星与交互、任务信息已确认。 |
| P1.7.5～8 | 软件与暂停菜单、教学及五幕日志、修复与单槽检查点、失败重试及终局已确认。 |
| P1.7.9～12 | UI 视觉、战斗与功能音效、音乐与环境音、资产及制作体系已确认。 |
| P1.7.13-A | 用户与 ChatGPT 完成一致性审查及音乐 Git 管理补充修订。 |
| P1.7.13-B | GDD v0.8 与专册仅本地归档，ARC-01～20 静态检查通过。未推送 GitHub。各项核验结果与追溯缺口见[测试日志](TEST_LOG.md)。 |
| P1.7.13-C | 已将 B 阶段的文档归档快进推送至正式 GitHub main，并核对远程 SHA。[受审提交 fc0851d](https://github.com/FreeGiv1ng/NieR-Panda/commit/fc0851d8af68d61cc5456904b8294582f1fb35eb) |
| P1.7.13-D | ChatGPT 通过 GitHub 对上述固定提交完成独立复审。结论为通过，无阻塞性设计问题，主体设计无需返工。[复审记录](TEST_LOG.md) |

### P1.8 定稿与归档进度

| 子阶段 | 状态及交付 |
| --- | --- |
| P1.8.1～2 | 已确认十二需求域、Must 继承及首版规模。 |
| P1.8.3～4 | 已确认 16 项 Should 的取舍、11 项 Could 与当前项目排除项。 |
| P1.8.5～6 | 已确认留项、参数、风险、六阶段开发路线及三首原音单轨修订。 |
| P1.8.7-A | 用户与 ChatGPT 已确认最终策划及归档输入。 |
| P1.8.7-B | GDD v1.0 完成本地归档，FZ-01～24 静态验收通过。证据及边界见[测试日志](TEST_LOG.md)。 |
| P1.8.7-C | 已将 B 的唯一归档提交正常快进推送至正式 GitHub main。[受审提交 a480868](https://github.com/FreeGiv1ng/NieR-Panda/commit/a480868cecab6f15eaa448f7fbfaebae8f5366b6) |
| P1.8.7-D | ChatGPT 通过 GitHub 连接器独立复审上述固定提交的文档及其相对父版本的差异。复审通过，无阻塞性设计问题，GDD v1.0 主体策划无需返工。 |
| P1.8.7-E | 已补记最终状态并完成文档静态核验，P1 游戏策划与 GDD 阶段正式完成。[开发日志](DEV_LOG.md) · [测试日志](TEST_LOG.md) |

## P2～P7 正式开发与验收路线

以下 6+7+8+7+5+3＝36 个主批次按批授权。表列各批使用的输入、应交付的成果及验收观察。批次可在保持范围、依赖与验收条件的前提下经确认拆分或合并，不预设固定日期、会话数、工时或推送次数。WB-01～10、UAW-01～10 按资产职责管理，BTV、RVT、GRV 按验证对象管理，分别保留原编号。

### P2 三维视觉原型 · 6 批

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P2-A | 阶段启动授权、冻结的规格 | BTV-01～08 核工具版本、许可、受控连接、场景与网格读取、试件建模、预览、可编辑源和 GLB 导出导入、Python 备用路线与清理。确认 D02 设备、字体与必要音频格式及许可。 |
| P2-B | A 的工具链和目标机 | M 型代表性环境的地板、墙体、材质、光照与固定斜俯透视基准。实看 HUD 构图、16:9 留边和输入映射。 |
| P2-C | B 的尺度、镜头与光照 | CLEANER、三大普通敌人模型族及白色玩家弹、Y/N 弹。验证真实轮廓、尺寸与命中部位，并用正式 CLEANER、三类弹丸复验 68° 镜头下的近墙可读性。 |
| P2-D | B、C 的环境与主体 | 瓦解、抽离、重组、传输的动态试件，含已纳入的 CLEANER 专属死亡解体试制。检查实际位置和反馈可读性。 |
| P2-E | B～D 的材质、模型与特效 | S/M/L/XL 四房型、Boss 主体、感染地面和代表性功能节点。用四房型、Boss 和大型功能实体检查遮挡、比例及关键状态辨识。 |
| P2-F | A～E 的可运行试件与设备 | 以 RVT-01～06 汇总材质光照、镜头、弹丸、特效、感染节点与压力证据。复验留边输入。阶段验收前用合法样本验证单轨播放、循环、Esc 连续、加载和异常回退。 |

P2-E.1 的四房与 R1 弹丸基线已通过固定提交独立复审。E.2 的三格 PANDA CORE、增强失稳、B05 与已接受的后方盲区已完成用户艺术验收、ChatGPT 材料复核及固定提交独立复审。E.2 工程基线为 b87d9a6905d10149e7090b3e7ad5e27513a5fe8b。[E.1 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/ARCHIVE.md) · [E.2 复审记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/ARCHIVE.md)

E.3 用户实际接受三种材质与实体、普通锚点与活动源、净化脉冲与逐格恢复、递归净化与再感染、三格 Boss 与危险地面同场。ChatGPT 完成独立材料初审及固定提交独立复审，接受该提交为正式工程基线，无须 R1。[E.3 固定提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/095f7fc93b6ed8279debe5ba6e27017bca079527) · [E.3 复审记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/ARCHIVE.md)

E.4 固定提交已通过 ChatGPT 独立复审，六类模型、16 个计划内实例、供能边界与通路几何均可追溯，零阻塞项、零必要修订项，无须 R1。[E.4 归档与固定版本](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/ARCHIVE.md)

E.5 九房视觉配置及五处连接／安全空间共用一个查看器。用户实际接受五项，ChatGPT 独立材料初审通过，无须 R1，按 DEC-113 正式归档并快进推送。E.6 从其固定版本汇总五批验收来源、实际运行、资产继承、RVT 覆盖和后续责任。E.5、E.6 固定提交均已通过 ChatGPT 独立复审，零阻塞、零必要修订。接受 `1e2497c73dec7cf669f8b125503c1c05658010b1` 为 P2-E 综合归档基线。P2-F 首轮 F.1～F.5 已本地送验。ChatGPT 独立复核未发现必要美术返工，F.4 自动化与 F.5 基础技术记录通过。F.3 在 R1 送验时因限 60 的 P95 未达标保留技术阻塞。用户随后依据 R1 原始记录接受本阶段风险，专项止于 R1。[DEC-114](DECISIONS.md#dec-114) · [E.5 固定提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/861605169e832e5f0d4b4a63a4f570442d0046d7) · [E.5 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/composition/ARCHIVE.md) · [E.6 综合验收矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md)

P2-A 首轮完成三组试件与 Godot 导入。R1 修复依赖并补齐原生调用和重连证据，BTV-01～08 技术自测全部通过。ChatGPT 对两轮复审包的文件与原始证据完成独立复审，八项通过。用户接受两轮成果、综审结论与受控 MCP 剩余风险。P2-A.6 据此归档，固定提交 `01b75ff640bfdf991b8c924ff335ae4730164e45` 已通过 ChatGPT 最终远程独立复核，无需修正。D02 采用当前开发机。[工具链操作说明](ART_PIPELINE.md) · [测试日志](TEST_LOG.md)

P2-B 固定提交 `3d56a14dc0a527591e7ac6183e0a777b2d6505b0` 已通过 ChatGPT 最终远程独立复审。P2-C 在该 68° M 房基准下复验 CLEANER、敌人与 R2 三类弹丸，用户接受当前近墙画面，资产达到 Visual Verified。P2-C 固定远程提交 `c41bb66a6e0f8cd96a4fdd1929f2f7704a72f324` 已通过 ChatGPT 最终独立复审，无阻塞性修正。P2-D 用户一次通过四类动态特效、CLEANER 两项专项和有限并发可读性，已完成 RVT-04 的 M 房代表性试件验收。ChatGPT 已初审 P2-D 首轮报告及画面，P2-D 固定提交 `88aedfc13d9c575946beecfa29f545acfca1da6e` 于 2026-12-05 UTC 通过 ChatGPT 独立复审，无必改项。[P2-D 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/ARCHIVE.md) · [P2-B 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-b/ARCHIVE.md) · [P2-C 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/ARCHIVE.md)

下表及 P3、P4 各批说明保留当时的移交状态。2026-12-13 的最终状态见 [DEC-135](DECISIONS.md#dec-135)。

| 历史风险 | 当时的验证责任 |
| --- | --- |
| PV-RISK-005 | P3-D 已测零擦弹支付、持续/停火回能、高密度逐弹收益及溢出。正式九房的零擦弹通关和长期经济由 P4/P6 验。[资源试件](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d/contacts) |
| PV-RISK-007 | 用户已接受四房操作尺度、贴墙、脱离及 CORE 实体绕行。P4-G 从 1.50 格开始接入，复验后方贴体全遮挡处的实际攻击预警、近墙弹幕视认及功能实体重叠。[阶段裁决](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/review.md) |
| PV-RISK-008 | P3-C、D 集中实玩通过。P3-D 在 125% DPI 原生窗口验证左键、右键、空格与留边。其他 DPI 待测。[实窗记录](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d/native) |
| PV-RISK-009 | 普通 Alt+Tab 及窗外松键已有付费射击事件和 Win32 时标。程序化激活特殊工具窗的结果随试次记录，保留 P3-B 曾保持捕获的风险。[P3-C 实窗](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/native) · [P3-B 历次记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/native/README.md) |
| PV-RISK-010 | P3-C 测实墙、关闭门、双移动体及 1500 格/s 薄墙的连续接触与落点。已测范围见[几何证据](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/geometry)，后续弹种、关卡实装及更复杂轨迹扩展时继续复验。 |
| PV-RISK-011 | 用户接受当前原型限 60 的 P95 偏差和高密试件危险辨识，回收证据限于受测试件。P6-C 按原门槛验证正式负载的帧稳定性、P95/P99、完整流程及长期回收；可感知卡顿按具体场景定位。 |
| PV-RISK-018 | D03 采用真实初始重叠、同刻白优先。P4 高压阵容的绕侧输出窗口与停发节奏继续跟踪。[候选对照](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/geometry) · [有限高度专项](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c-final) |
| PV-RISK-012 / 019 | P3-E/F 已接入跨房世界、H/F 及检查点。P4 复验正式连接、回返、R5 三批攻击、F 部署及未领 F 的主线路线。[工程证据](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-f) |
| PV-RISK-013 | 已有真实事务失败、写者进程终止和恢复证据，F-R01 补强同节点诊断与重试。原始 CP-03 偶发故障根因待查，P6 在实际交付环境验证异常恢复，物理断电待测。[本批证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/README.md) |

P3-G 已用 1.20、1.50 格两档实测 PANDA CORE 本体阻挡、合法后方路径及相机遮挡。用户接受 1.50 格作为 P4-G 实战起点，最终尺寸及正式攻击中的后方危险可读性待验。P4/P6 复验 PV-RISK-005 的真实经济、007/010/018 的混合实体与阵容。三档限 60 的 P95 均超过 16.67 ms，P6-C 按原门槛承担 PV-RISK-011 完整负载与长期回收。其他 DPI、特殊工具窗继续跟踪。[原始画面与路径](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/core) · [帧时与复测](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/perf)

P3-D 对 PV-RISK-007/010 增测真实 3.6 格闪避、闭门与斜向滑墙、分段相对擦弹和脉冲同刻消弹。PV-RISK-009 的普通失焦、恢复与新按键已跑原生输入，特殊工具窗继续开放。PV-RISK-011 本批只测有限负载与重复释放，P6-C 负责长期及完整战斗。PV-RISK-018 后续还需正式追击/转向阵容。[本批技术矩阵](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d)

阶段交付为可以打开、观察和操作的视觉原型，具备工具链与视觉压力证据，由用户确认基础画面、角色、敌人与 Boss 方向。独立玩法原型保持冻结。P2 已归档九房视觉组合；正式九房连续游玩、玩法规则及完整资源接入由后续批次验证。

### P3 核心玩法 · 7 批

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P3-A | P2 的尺度、资产及验证基准 | 建立正式场景与配置组织、事件和测试基础，交付可复现的起始状态。 |
| P3-B | A、正式相机与房型 | 接入移动、即时瞄准、相机与墙体碰撞，验连续转向、边缘输入和贴墙滑动。 |
| P3-C | A/B 的战斗平面、几何与输入 | 实体弹丸、连续碰撞、抵消、伤害与免伤。D03 在相关验收前裁决，检查白锥与黑体、同刻及高速边界。 |
| P3-D | B/C 的移动、弹丸和伤害事件 | 共享能量、闪避、净化、擦弹、回能，验证竞争顺序、资格、扣费和清理。 |
| P3-E | A～D 的状态与能力 | 感染方格、锚点、递归与再感染，统一任务、功能节点和供能基础。验收前裁决 D04，试制 D05。 |
| P3-F | E 的任务和节点状态 | 实现 H、F 扩容和检查点事务、单槽持久化及统一重试。独立验 F 满血领取、先领后存、先存后领及失败回滚。 |
| P3-G | A～F 的正式系统 | 核心战斗综合测试场景，执行机制与边界回归，用户实玩手感。交付可复用系统及后续 UI、敌人和房间所需的真实事件接口。 |

2026-12-06，P3-A 交付 R1 正式入口、四房及相机、会话与逻辑时钟。ChatGPT 对其固定提交的 P3A-01～15 独立复审全部通过，性能结论限于起始基准，零阻塞、零必要修订。用户无需对该批专项实玩。P3-B 获准将 B-I～III 连续实施并统一归档，保留 B 档待用户体验。D03～D05、PV-RISK-010 弹丸连续碰撞及 P6-C 长期负载各按原责任跟踪。[P3-A 复审补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/README.md) · [P3-B 技术交付](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md)

同日后续，P3-B 技术复审、用户六项试玩均通过，接受 B 档与该批固定提交。P3-C 在同一会话接入三种实体弹、连续接触、消弹、伤害、保护与真实失败，交付独立五组试玩及 N04-S 候选。D03 待裁决，P3-C 最终验收待办。P3-D 需另获授权。[P3-B 最终补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md) · [P3-C 工程与证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/README.md)

阶段交付为正式核心战斗测试版本、边界检查证据和用户操作反馈。P4 使用已验的系统与事件，P5 接入正式界面。

### P4 敌人、关卡与 Boss · 8 批

2026-12-06，P3 最终验收完成。八种敌人和统一部署已接入正式会话，通过隔离 F6 阵容验证。ChatGPT 对 P4-A 主体固定提交的独立复审提出 R01 必要修订，并在 R01 固定提交 `c3f1d91c4f5080b364cd35caffe518eeba8dfe8b` 上确认原免伤反例已修复，接受 CP-01 有限诊断。[P3 最终复审](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/review.md) · [P4-A 主体](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/README.md) · [R01 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-final/README.md)

2026-12-07，P4-A 最终验收完成，归档完成。ChatGPT 对 R02 固定提交的增量独立复审通过，确认 DEC-119 的局部回退落实正确，无新增阻塞性问题。用户在 R02 上实际完成六组集中试玩，全部通过。[P4-A 最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/ARCHIVE.md) · [独立复审范围](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/review.md) · [用户试玩记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/USER_REVIEW.md)

P4-A 归档时，P4-B 待用户明确授权。正式房卡首轮按 DEC-120 试制低血量、多单位的普通敌群，主要增加定点射击与追击箭头。各房实际数量、位置、发射相位、复制预算和难度曲线须结合空间逐房验证，由用户确认。增设敌群时关注实际弹丸峰值、碰撞与同刻循环搜索开销，以及走位空间和弹幕可读性。PV-RISK-011 保持开放，P6-C 执行原严格门槛。D05～D07 留对应阶段裁决。[后续平衡基线](DECISIONS.md#dec-120) · [R02 工程证据与 D02 风险](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/README.md)

2026-12-07，用户授权 P4-B.1～B.6。工程从 T1 连通 T2、系统异常、CP-01、单向 P-01、R1/H-01、R2/H-02，止于 LINK-03 的 R3 接口。主体交付后，用户完成六项集中试玩，ChatGPT 通过主体固定版本独立复审。用户提出跨房镜头舒适度问题，R01 单独登记镜头取样、实窗录像及体验复验。此后，用户通过 R01 五项专项，ChatGPT 通过修订复审，P4-B 最终验收及归档完成。用户已明确授权在本归档后制作 P4-C 的 R3 与出口边界。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/ARCHIVE.md) · [本批证据与试玩入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/README.md)

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P4-A | P3 核心系统与 P2 正式资产 | 已最终验收并归档。八种非 Boss 敌人、统一安全生成、弹幕编组与生命周期，含有限复制预算、普通解保和混合属性。 |
| P4-B | A 的阵容与正式房卡 | 四间战斗房及其教学、通信异常、CP-01、三文件与黑白部位、走廊、H 与门禁已接入正式入口。主体工程自测、六项实玩及主体固定提交独立复审均通过。R01 五项用户体验接受，固定修订技术复审通过。P4-B 最终验收与归档完成。 |
| P4-C | 接续 P4-B-Final | F5 已接通 R3 与休整区入口前的交付边界。两条治理路线、失败回滚与双率完整轨迹已实测。用户接受四项试玩及本卡 M→L 取舍。固定工程独立复审通过，最终验收与归档完成。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/ARCHIVE.md) · [工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/README.md) |
| P4-D | C 最终归档、A 的复制与保护 | 正式主线已接通休整区、CP-02、P-02、R4、LINK-04/H-03 与 R5 接入口。原三敌通过用户五项与主体独立复审，七敌按授权完成工程检查后归档，七敌后续已随 E 获用户整体接受与增量复审通过。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/ARCHIVE.md) [工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/README.md) |
| P4-E | A、节点与部署系统 | 工程已接通 R5 固定 30 秒守护和 LINK-05 边界，五敌与八敌三战术、两种失败恢复及双率轨迹已实跑。七敌 R4 与 R5 已获用户整体接受，合并增量独立复审通过，DEC-124 已结案。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/ARCHIVE.md) [工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/README.md) · [集中试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/PLAYTEST.md) |
| P4-F | A、P3-F 与房卡配置 | 基线已独立复审，用户通过 CP-03、R6 两类入场、七敌战斗与恢复、P-03。R01 的 F 独立支线和 R5 三波守护均已通过实际试玩，无补充意见。固定版增量独立复审通过，最终验收及归档完成。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/ARCHIVE.md) · [P4-F-R01](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f-r01/README.md) [工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/README.md) · [试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/PLAYTEST.md) |
| P4-G | P2 Boss 造型、P3 战斗及 A 的保护和生成 | G1～G5 工程与 G6 自动整战完成。两条容量路线真实击败并写档，I／II／III 均从 CP-BOSS 恢复；主体独立复审通过并接受五项用户体验。三项裁决已登记，R01 新版 B05、直接记录及整战体验移交 H。[需求与实测](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/COVERAGE.md) · [待裁决](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/DECISION_REVIEW.md) · [试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/PLAYTEST.md) |
| P4-H | A～G 的阵容、房卡和资源 | 已通过四区九房、三座单向传输、实际 H/CP/F、5/6 容量从空槽至完成档、各检查点回滚与真实终局跨进程读回的工程验证。新版实际体验及 P4 最终验收待办。[需求、结果与证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/COVERAGE.md) |

| P4-G 内部任务 | 交付与观察 |
| --- | --- |
| G1 | 主体、实体阻挡、受击及发射结构。裁决 D06 的其他敌弹与 Boss 碰撞。 |
| G2 | B01～B04 四个模块逐个验证，保留真实弹丸、属性与攻击时序。 |
| G3 | B05 三香扫描。主体为三轮九弹，R01 强化首轮试制为十一轮三十三弹、30 格/秒，核同一预警和锁定平行路径。 |
| G4 | 阈值、三阶段、等待及激活单保护核心、有限外围 N04 与防死锁。裁决 D07 长期占点回退。 |
| G5 | 胜败时序、从 CP-BOSS 完整重试、最终根逻辑净化与同槽终局写入。 |
| G6 | 整场用户实玩、公平性及回归，检查同死、保护等待和空间压力。 |

G1～G6 是 P4-G 内部任务。阶段交付为可从教学走到真正胜利的逻辑通关版本。临时功能性 UI 和基础反馈可用于验证，正式视听在 P5 验收。

2026-12-08，P4-G 按用户授权完成归档，用户已接受主体五项体验并完成 D06、D07、阻挡半径裁决。R01 经工程验证交接新版 B05 和直接存档。P4-H 覆盖未领 F／可选存点跳过、六容量、最近有效档回滚、唯一胜利、全局根逻辑净化及同槽完成记录。P5 启动时用户补充完成这三批的综合验收，并免除额外独立复审。[H 阶段验收补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/README.md) · [G 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/ARCHIVE.md)

### P5 剧情、UI、音效与视觉特效 · 7 批

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P5-A | P4 完整逻辑，正式制作前确认 D01 | 原创 XP 静态桌面、软件窗口、UI 主题与主界面，核原创资源、字体和存档入口。 |
| P5-B | 软件主题、P3/P4 真实状态 | HUD、任务、暂停、CP、失败及异常窗口。验 F 第六格和回滚、R3/R5/B 信息、留边输入。 |
| P5-C | 教学、五幕与真实游戏事件 | 情境提示、五幕、日志及基础报告。验合法教学跳过、胜利和真实终局写入结果。 |
| P5-D | P2 特效试件、P4 的传输与胜利顺序 | 正式特效与传输，独立验收 CLEANER 专属死亡解体和最终逐级视觉净化。跳过纯演出仍完成必要结算。 |
| P5-E | 游戏事件及 A0～A3 声音层级 | SA-01～12 音效族、AMB-01～04 四区环境音及混音。用户听辨失败、危险、命中及保护。 |
| P5-F | DEC-130、131、135 与 P2 播放验证 | 三首对应 8-bit 选曲。以接管提示和 B 房入场切换，核对单轨、循环、暂停及恢复。本机课程试听与公开版缺轨静默分开登记。 |
| P5-G | A～F、P4 真实事件 | 合并验收完成。引用既有工程记录和用户实玩，覆盖音画、输入、演出、胜利、净化、报告和实际写入。未另设 G 专场。 |

阶段交付为具正式画面、UI、五幕剧情、声音、音乐状态与最终报告的游戏版本。对照真实事件及用户体验验收，资源许可与试听证据分别登记。

2026-12-08，用户接受 P5-A/B/C。Wave 1 复审修订 W1-01、02 在 Wave 2 增量复审中通过，D/E/F 工程主体通过。[Wave 1 收束](evidence/p5-wave1/FINAL.md) · [Wave 2 历史记录](evidence/p5-wave2/README.md)

2026-12-13，P5-W2-01 专项通过。采纳机体随动短提示、取消自动任务和指路、提前两次切歌、增强三类反馈。用户确认实际综合体验，P5-G 并入阶段归档。D08、D09、PV-RISK-011 及其余历史遗留风险已关闭。用户接受现状，原测试结果、资源分发范围和 P6-C 验收指标保留。[DEC-131～135](DECISIONS.md#dec-131) · [P5 结项](evidence/p5/ARCHIVE.md)

### P6 综合测试与打磨 · 5 批

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P6-A | P5 集成版本与各机制证据 | 全机制回归、异常输入和快照测试，逐项登记缺陷及复现条件。 |
| P6-B | 可通关版本与房卡目标 | 初见教学、熟练完整流程、未领 F、低血存档、主动跳点、多次 Boss 失败与静音试玩，记录资源、实际耗时及体验。条件允许时邀请未参与设计的同学试玩。 |
| P6-C | D02 设备、正式资产及密集战斗场景 | 连同 HUD、真实音效、单轨音乐测稳定帧率、P95/P99、资源回收和兼容性。 |
| P6-D | 候选提交、逐资源许可记录 | 在独立干净 Clone 验完整工程及获准运行资产、单轨加载回退。另恢复历史稳定提交与对应资源。 |
| P6-E | A～D 的缺陷、风险与复验记录 | 按五级体验评价和 BUG-P0～P3 收束，形成有证据的候选发布版本。严重问题逐项判断，必要机制、性能和资源完整性须过 G2。 |

条件 Should 只在 G3 满足并获用户授权后实施，随后回归受影响的必要机制。记录仍未验证的风险与资源缺口。P7 以通过阶段验收的候选版本为起点。

2026-12-13，用户授权合并执行以上五批。沿用 [P5 移交](evidence/p5/ARCHIVE.md#handoff) 和 P0～P5 历史验收。首次导入产生的冗余文件和 B05 蓄力首帧长间隔已处理。用户以默认运行达标作为本次阶段性能条件，接受单独限 60 的偏差，实测及原门槛均保留。见 [DEC-136](DECISIONS.md#dec-136)、[性能实测](evidence/p6/PERFORMANCE.md) 和[版本恢复](evidence/p6/RESOURCES.md)。未授权条件增强或后续阶段。

### P7 正式发行与项目归档 · 合并执行 A～C

2026-12-14，按 [DEC-138](DECISIONS.md#dec-138) 调整最终交付目标。原路线的结课报告、答辩、PPT、视频、实机演示和专项截图不再列入交付，保留历史证据。无 P8。

| 主批次 | 输入与依赖 | 职责、交付物与验收 |
| --- | --- | --- |
| P7-A | 已验收的 P6 候选版本 | Windows x64 正式构建，在独立环境依运行说明启动并验证。 |
| P7-B | 实际游戏、设计与测试证据 | [README](../README.md) 供玩家和仓库访问者使用。[项目报告](PROJECT_REPORT.md) 总结设计、工程、验证及协作经验。 |
| P7-C | A/B、候选源码与发行包 | 核验两条整线、失败恢复、跨进程、终局、默认性能、包内资源及干净克隆和历史恢复。按 [DEC-139](DECISIONS.md#dec-139) 分开候选归档、用户体验与独立复审。 |

P7-C 已复核 P6-D 的版本恢复链。游戏独立运行，无需开发工具、私有路径或联网下载。用户接受公开版音乐静默、已知非阻塞问题及性能偏差。ChatGPT 合并独立复审零新增阻塞项、零必要修订项。按 [DEC-140](DECISIONS.md#dec-140) 发布原验收包，标签保持指向 [1fdddf9779f1d64139f3657700a48d6d9ec084e4](https://github.com/FreeGiv1ng/NieR-Panda/commit/1fdddf9779f1d64139f3657700a48d6d9ec084e4)。用户验收、复审和附件校验见[正式记录](evidence/p7/RELEASE.md)。

### 十二需求域的制作与验收落点

| 需求域 | 制作批次 | 主要验收位置 |
| --- | --- | --- |
| 01 游戏定位与主线结构 | P4-B～H、P5-C | P4-H 逻辑通关，P6-B 熟练与初见流程 |
| 02 玩家与基础战斗 | P3-B/C | P3-G 手感，P6-A 回归 |
| 03 资源与主动能力 | P3-D/E、P4-E | P3-G 竞争与资格，P6-B 高压资源 |
| 04 感染与环境机制 | P3-E/F、P4-C/G | P4-H 跨房恢复，P6-A 异常 |
| 05 敌人及最终 Boss | P4-A、P4-G | P4-G 逐模块与整战，P6-B 公平性 |
| 06 关卡及任务 | P4-B～H | P4-H 任务、门禁与真实区域切换，P6-B 节奏 |
| 07 生命恢复与存档 | P3-F、P4-F/H、P5-B | P3-F 事务与 F，P4-H 未领 F，P6-A/B 重试与低血 |
| 08 三维资产与视觉表现 | P2-A～F、P4、P5-D | P2-F 风格与压力，P5-G 视觉，P6-C 性能 |
| 09 游戏 UI 与软件包装 | P2-B/F、P5-A/B/C | P5-G 真实状态与输入，P6-C 兼容性 |
| 10 教学、剧情与演出 | P4-B/G、P5-C/D | P5-G 演出与结算，P6-B 初见试玩 |
| 11 音效、音乐与环境音 | P2-A/F、P5-E/F | P5-G 试听，P6-C/D、P7-C 音乐许可与交付 |
| 12 制作、测试与交付 | P2-A 起各批留证，P6-A～E、P7-A～C | 批次及阶段复审，P6-E 候选、P7-C 最终交付 |

### 增强事项与门禁

原三项纳入的 Should 分别独立验收。S06 经 DEC-125 纳入 R5 三波守护验收。F 在 P3-F、P4-F 与 P5-B 验证领取、部署和真实反馈。CLEANER 死亡解体已在 P2-D 完成隔离视觉试制，P5-D 接入正式死亡和恢复事件后独立验收。最终逐级视觉净化在 P5-D 制作、P5-G 结合整段结局验收。

六项条件评估位置为 Boss 额外攻击 P4-G/P6-B、Boss 专属镜头 P5-D、CLEANER 外观 P2-C/P6、环境 P2-B/E 与 P6、感染 P3/P5-D/P6、综合视听 P5-G/P6。逐项前提与取舍见[GDD 的 Should 表](GDD.md)。DEC-125 调整后的六项延期 Should、十一项 Could、Won't 均无首版任务或专用占位资产。

| 管理门禁 | 进入或通过的条件 |
| --- | --- |
| G0 启动 | 用户与 ChatGPT 明确本批范围、依赖、交付、禁止事项及用户授权，核工具安全、相应许可与可恢复起点。 |
| G1 功能 | Codex 提供可复现的正确性检查及回归证据，用户完成必要的操作、艺术或试听验收。关键机制问题未解决时保留待验。 |
| G2 综合交付 | 汇总必要机制、全流程实玩、正式性能、资源完整性和版本恢复证据。未处理 BUG-P0/P1 阻断正式交付。 |
| G3 条件增强 | 对应基础项达到 GDD 表中前提，有实际收益、明确制作成本、保障 Must 进度及验收、独立登记验收要求，并获用户授权。有共享技术或资产收益时可同批制作。 |

按批次及一级阶段两层验收。自 P2-A.6 起，先策划并统一授权，Codex 实施、自测并留证，用户按需实际验收关键操作、艺术方向、Boss 体验和最终视听。Codex 完成修正、回归和归档，审查后按清单暂存、提交并正常快进推送指定正式 `main`。随后 ChatGPT 复审固定远程提交，再策划与授权下一批次。本批具体 Git 限制优先。复审问题按获准范围修正、回归和补充同步。技术自测、用户验收和独立复审分别记录，一般复审结果可随下一批归档补记，一级阶段结项时核齐。同类问题原则上两轮自动修正仍受阻时，提交异常、已试方案及证据。[Git 工作流程](GIT_WORKFLOW.md)

风险采用 Open、Mitigated、Verified、Closed，延期或无适用对象用 Deferred/N/A，关闭须有证据和验收。P5 收束时按用户明确接受现状关闭的项目在 DEC-135 单列，未实测的条件不标记为 Verified。G0～G3 与 BUG-P0～P3 独立使用。裁剪依次考虑非必要 Could、非必要 Should、保持必要品质的较简实现，涉及 Must 则提交策划变更。各一级阶段建议使用独立主要 ChatGPT 会话，Codex 按实际批次交接。留项与风险责任见[GDD](GDD.md)和[原型报告](PROTOTYPE_REPORT.md)。
