# NieR:Panda 开发日志

## 2026-12-01 · P0 环境搭建与 MCP 接入

| 顺序 | 工程变更 | 结果 |
| --- | --- | --- |
| 1 | 在 Windows x64 上使用 Godot 4.7.2 标准版，在项目根目录建立空白三维工程。 | 主场景为 `res://main.tscn`，根节点为 `Main`（`Node3D`）。 |
| 2 | 按提交 `20ca9bd083ad752d81fdcd7913cf217712512597` 获取 OREBRON/godot-mcp。使用独立安装的 Go 1.27.4 校验依赖、执行静态检查和短测试套件，编译 Windows x64 服务端。 | 将 `godot-mcp.exe` 安装在工程目录之外。项目级 Codex 配置显式指定引擎与工程路径，并在本工程启用编辑器插件。 |
| 3 | 首次验收分别检查游戏运行时和编辑器连接。 | 游戏运行时验收通过。Windows 排除了 TCP 端口 6500–6599，覆盖插件尝试的 6510–6529，编辑器桥接启动失败。 |
| 4 | 备份插件原件，仅将 `addons/godot_mcp/plugin.gd` 的 `FIRST_PORT` 从 6510 改为 16510，保留 20 个候选端口、回环监听和令牌认证。 | 编辑器实际监听 `127.0.0.1:16510`，Codex 原生客户端完成编辑器验收及运行时回归。当前插件版本应标记为固定上游提交加本地端口补丁。 |
| 5 | 清理临时场景、脚本、测试驱动和运行引导文件，重新打开空白主场景。 | 新 Codex 会话读回唯一根节点，P0 记录中的主场景 SHA-256 与修复前一致。 |

以上按 P0 当日的书面记录整理。原始安装与回滚记录保留在本地。两次验收的范围与结果见 [P0 验收摘要](evidence/P0-验收摘要.md)，逐项观察见[测试日志](TEST_LOG.md)。

## 2026-12-02 · P1.1 游戏定位与核心体验归档

P1.1 讨论已完成。本次归档以 GDD v0.1 保存已确认的设计方向，另册记录决策理由、待定事项与候选创意。P1 仍处于策划阶段，GDD 尚未冻结。本次工作限于项目文档。[游戏设计文档](GDD.md) · [决策记录](DECISIONS.md) · [创意池](IDEA_POOL.md)

## 2026-12-02 · P1.1 归档后的版本管理基线

当时在原工程目录初始化了本地 Git 仓库，主分支为 `main`。首次本地基线的提交标题为 `chore: establish project baseline after P1.1`，收录了工程配置、空白主场景、插件源码与 UID、项目规范、P0 证据和 P1.1 文档。该基线仅供本地追溯。

本机保留固定提交 `20ca9bd083ad752d81fdcd7913cf217712512597` 及编辑器端口补丁。`FIRST_PORT` 为 16510，`PORT_TRIES` 为 20。核查该上游提交时未找到独立许可证文件或明确的许可声明，公开分发插件源码前仍需核实授权。机器专用的 `.codex/config.toml` 和安装路径记录留在本地。

补充了缓存、认证文件和产物的忽略规则，并在[项目协作规范](../AGENTS.md)中接入[Git 提交与文档同步规范](GIT_WORKFLOW.md)。按用户要求在 GitHub 创建了公开空仓库 `FreeGiv1ng/NieR-Panda`，游戏名称仍为 NieR:Panda。本次仅创建远端空仓库和本地基线，未配置 Git 远程地址或推送文件。设计版本仍为 GDD v0.1。

## 2026-12-02 · 首次推送前的公开基线整理

先将原工作区（含 Git 元数据、忽略文件和插件）备份到仓库外的私有目录，逐文件核对内容，并另存可独立恢复旧提交的 Git bundle。公开 `main` 使用单独的根提交。插件源码及 UID、带本机路径的原始验收记录、机器配置和备份均保留在本地。公开文档保留 P0 验收摘要和[可选 MCP 安装说明](MCP_SETUP.md)。

公开工程省略编辑器插件启用项。本地继续使用原配置、上游固定提交和端口补丁。只在发布用索引中剥离该设置，本机工作区可见这一处预期差异。提交者使用项目 GitHub 账号的 noreply 身份。此次仅整理版本历史，未执行首次推送，P1.1 策划状态未变化。

## 2026-12-02 · P1.2 世界观与剧情归档

[GDD](GDD.md) 从 v0.1 更新至 v0.2，保留 P1.1 的定位与操作、房间、镜头及软件包装设计，补入 P1.2 的时代背景、数字世界、玩家身份、病毒与最终核心、五幕剧情及叙事载体。教学结束后的软件感染解释正式查杀阶段的一命规则，生命与重试细则交接给 P1.3。

[决策记录](DECISIONS.md) 追加 DEC-008 至 DEC-015；[创意池](IDEA_POOL.md) 记录 IDEA-009 至 IDEA-011 的推荐级别和 IDEA-012 至 IDEA-019 的采纳边界。[历史资料](references/P1.2-熊猫烧香历史资料.md) 收录四个来源及其与虚构剧情的区别。[路线图](ROADMAP.md) 登记 P1.2 完成，P1.3 待开展，范围冻结仍安排在 P1.8。

本次归档基于 `main` 的 `956d6af2a2189cd51a908f192a396bee4ffd02c9`。开始时暂存区为空，工作区仅有 `project.godot` 的本地插件启用项差异。文件范围与内容的检查见[测试日志](TEST_LOG.md)。

## 2026-12-02 · P1.3 核心玩法设计归档

P1.3.7 以本地 `main` 的 P1.2 提交 `8633b7e5f038740a1603361bc3d0418a213505c3` 为基线。开始时暂存区为空，工作区已有 `project.godot` 的本地插件启用项差异。本次仅维护策划文档，未实现游戏功能或运行实机测试。

依据用户确认的 P1.3.1 至 P1.3.6，归档房间循环、操作与弹幕、生命伤害、检查点与存档、原创杀毒机制、战斗反馈与难度。GDD 更新为 v0.3，仍在策划中。教学后的中央支持失效与紧急独立执行剧情延续，正式查杀的生存规则改为阶段性检查点。[游戏设计文档](GDD.md) · [决策记录](DECISIONS.md)

创意池扩至 27 项。P1.3 范围列明 18 组 Must、9 组 Should、后续候选与排除项。测试计划登记机制专项、36 项体验标准与完整流程试玩，待对应阶段执行。[创意池](IDEA_POOL.md) · [测试日志](TEST_LOG.md)

P1.3.7 完成文档验收，路线图登记 P1.3 已归档、P1.4 待开展。本轮成果仅本地，未推送 GitHub。[开发路线](ROADMAP.md)

## 2026-12-02 · P1.4.7 敌人与 Boss 设计归档

归档起点为 `main` 的 `dd2b431946a6a0c2620a6a50e5e55da39a8f5e33`（GDD v0.3）。本地远程跟踪引用 `origin/main` 指向同一提交。八份指定文档与基线一致，暂存区为空。工作区已有一处 `project.godot` 的本地插件启用项差异。归档前记录了主场景、工程配置与本地插件的内容哈希。

按用户确认的 P1.4.1 至 P1.4.6 整理敌人分类、普通行为、特殊功能、编组与生成、综合战斗和 PANDA CORE。GDD v0.4 收录八种基础原型与两种变体，以及三阶段 Boss、五组攻击和最终恢复条件。候选房间、演示参数与原型风险分别列出，范围仍待 P1.8 冻结。[游戏设计文档](GDD.md)

追加 DEC-032 至 DEC-048 和 IDEA-028 至 IDEA-031。记录单代复制从 Could 提升为 Must、绝对保护从 Should 提升为 Must、Boss 专属镜头从 Could 提升为 Should，以及混合弹幕排列取代旧属性约束的经过。S01 保留原编号和原 Should 记录，现按 EM09 验收。敌人与 Boss 的 EM01–EM18、ES01–ES06 与既有核心玩法需求交叉引用。[决策记录](DECISIONS.md) · [创意池](IDEA_POOL.md)

本轮工作限于正式文档维护与一致性核对。新增 36 项体验标准、10 项机制专项均待测，未实现游戏功能或运行游戏。成果仅本地，未推送 GitHub。P1.5 关卡设计待另行授权。[测试日志](TEST_LOG.md) · [开发路线](ROADMAP.md)

## 2026-12-03 · P1.V 独立玩法验证归档及 P1.5 交接

在 P1.4 完成后、正式关卡布局制定前插入 P1.V，通过独立 Godot 三维灰盒验证玩家操作、资源取舍和连续战斗体验。独立本地仓库保存游戏、参数及原始证据，正式仓库仅登记规则、结果与后续问题。v0.1 基础操作经 v0.1.1 调整移动与弹丸；v0.2 核心机制经 v0.2.1 改进净化、擦弹与非颜色辨识；v0.3 组合四个 Arena；原可选的 v0.4 经授权实现四房、复制与保护、节点守护及供能、有限修复和内存检查点。六轮用户试玩均有记录。最终用户首次无失败通关，认可连续流程；剩余的地面选路、守护拦截动机及速杀后空等交由关卡设计处理，原型以 v0.4 冻结，跳过 v0.4.1。

原型历史记录包括 19 套 652 项物理回放、干净副本 25 份结果逐字节一致和八组窗口瞄准。本轮完整阅读正式八份与原型十二份文档，核对四份原型总结、正式旧条款、原始证据和三批用户决定。本轮进行文档及 Git 核验，未运行游戏。23 项 PF 逐条处置，GDD 更新为 v0.5，DEC-049～056 补充普通敌我接触、闪避输入、能量仲裁、净化几何、方向盾、安全生成、普通核心解保和守护结算。其余结论分别保留原文、澄清恢复输入、确定性配对与连续换向的边界，或交 P1.5～P6 进一步比较。既有创意编号、优先级和两期正式测试状态沿用。

P1.5 接收低压学习与组合递进、绕盾空间、感染地面与锚点布局、守护拦截/速杀及有限分批候选、低血检查点、修复与重复成本、自主推进及休整节奏。高密度能量收益、偶发瞄准、极高速碰撞精度、持久化、感染网络、完整 Boss 与外部长期试玩等共 21 项风险仍待对应阶段复验。本次成果仅本地归档，P1.5 待另行启动。[验证摘要](PROTOTYPE_REPORT.md) · [游戏设计](GDD.md) · [决策记录](DECISIONS.md) · [路线图](ROADMAP.md)

## 2026-12-04 · P1.5.10 关卡策划归档整理

用户与 ChatGPT 已确认 P1.5.1～P1.5.9 的策划。将 GDD 从 v0.5 更新至 v0.6，新增九房关卡专册，整理四区拓扑、局部空间、门禁、感染依赖、生命资源与恢复区段。PANDA CORE 的三阶段循环、必要部署、根感染和同槽终局写入均有对应专项。正式规则、首轮参考配置和待验证参数分开标记。[游戏设计](GDD.md) · [关卡设计](LEVEL_DESIGN.md)

DEC-057～067 追加本阶段结论。保留 56 条原决策正文和 31 个创意编号，更新 S04／IDEA-023 的一次容量扩展、普通修复舱的领取条件、普通与 Boss 解保的同刻差异，以及终局记录与原检查点规则的关系。已将 15 项原型输入逐项关联到正式场景、待取样的观测和未结风险。[决策记录](DECISIONS.md) · [创意池](IDEA_POOL.md)

开始时正式 main、本地远程跟踪分支及 GitHub main 均指向 `68f78618d1131379ef2ef68c5baaf3b280faa526`。工作区已有 project.godot 的本地插件启用差异，暂存区为空。仅在正式工程维护七份授权文档，原型仅只读核对。按用户补充的最终审查表收录 22 项 LV 映射，按历史专项表收录 115 条可核项目，TUT／INF／DEF 的 49 项仅保留编号范围和无编号覆盖要求，另有 10 项教学场景缺原文。两期正式体验与机制基线沿用原表。本文档版本仅本地，远程同步待授权。P1.6 及后续阶段待开展。[测试日志](TEST_LOG.md) · [路线图](ROADMAP.md)

## 2026-12-04 · P1.5.10 独立复审补遗

ChatGPT 独立复审了本地归档提交 `e47ae27c8b6c31b48494762300a3ca9cd2d232a9` 的 13 份 Markdown，主体关卡设计通过。本次在 GDD、关卡专册与现行决策中明确检查点窗口的暂停、展示与跳过反馈，B05 锁定瞬间的三条平行弹道，第二阶段等待保护核心安全部署时的免伤规则，以及历史优先级与 R6 基准组合的关系。GDD 维持 v0.6，策划中、尚未冻结。

核对 P1.V 最终报告审查与推送后核验记录，路线图已登记全阶段验收通过及 v0.5 远程基线。P1.5.10 的复审结论、历史清单缺口及本轮静态核对见测试日志。本次补遗仅本地，P1.6 待开展。

## 2026-12-04 · P1.6.11 美术规范最终归档（A～C）

开始时正式 main 和本地 origin/main 同为 `4e5cb45587a11053e63508023cd3814afe8a8124`。GitHub 连接器只读比较该提交与 main，结果 identical、领先 0、落后 0。暂存区为空，工作区已有 project.godot 的编辑器插件启用差异。本次隔离该文件。独立原型 main 为 `6bd2361a9757a13745848a8b0cc341e8ef0e304b`，只读状态检查干净。

GDD 从 v0.6 更新至 v0.7，仍在策划中、尚未冻结。新增[美术专册](ART_DIRECTION.md)，整理 P1.6.1～10、G1～G4，归档固定透视与完整墙体、实体颜色与三大敌人模型族、B05 真实弹道预警、方格感染与三层净化、节点及传输表现。同步九房卡、门槛和区内中心、再感染与快照、N04-S 实际黑白部位。Godot＋Blender、GLB 包装、工具验证、分批自动验收与相对难度工作包均登记为后续制作依据。

更新 GDD、LEVEL_DESIGN、DECISIONS、IDEA_POOL、ROADMAP、两份日志和 PROTOTYPE_REPORT，连同新增专册共九份 Markdown。DEC-068～079 记录本次取舍，既有 DEC、IDEA、PF 与历史证据按原编号追溯。对照旧规则、核验房间和感染格几何、资产统计、文档引用及隔离状态，方法与逐项结果见[本轮文档验收](TEST_LOG.md)。

本条随九份文档在本地 main 单独归档，提交题名为 `docs: finalize P1.6 art direction and update GDD v0.7`，可用 `git log -1 --format=%H -- docs/ART_DIRECTION.md` 在此归档版本读取完整提交号。仅本地，未推送。未执行工具安装、模型制作、工程实现或游戏运行测试。P1.6.11-D 待 ChatGPT 独立复审，GitHub 同步与后续阶段另候授权。

## 2026-12-04 · P1.6.11-D 远程同步与独立复审

A～C 本地归档后，用户补充授权推送。Codex 完成公开范围审查，将归档提交快进推送至 FreeGiv1ng/NieR-Panda 的 main，并核验远程 SHA 与本地 HEAD 一致。[受审提交 c6102a2fc860fba4a6dfce7ae77b4aa64d4a7c36](https://github.com/FreeGiv1ng/NieR-Panda/commit/c6102a2fc860fba4a6dfce7ae77b4aa64d4a7c36)

用户确认 ChatGPT 已通过 GitHub 完成独立复审。结论为通过，无阻塞性设计问题，主体设计无需返工。P1.6 美术策划归档完成。本次仅更新路线图与两份日志。GDD 仍为 v0.7，策划中、尚未冻结。P1.7、P1.8 与 P2 均待开展。[复审结果与证据边界](TEST_LOG.md)

## 2026-12-04 · P1.7.13-B UI 与音频正式文档归档

归档起点为正式 main 的 `b7b2e313d8c590176920c13f65191c9896bf2800`，与本地 origin/main 一致，领先／落后均为 0。GDD v0.7，最后一条 DEC-079。暂存区为空，工作树只有 project.godot 的编辑器插件启用差异。该差异留在工作树。原型保持隔离。

按用户与 ChatGPT 的 P1.7.1～12 确认稿、13-A 审查和音乐 Git 管理补充修订，建立 [UI 与音频专册](UI_AUDIO_DESIGN.md)，将 [GDD](GDD.md) 更新至 v0.8。DEC-080～091 逐项记录取舍；31 个原 IDEA 编号保留，更新其中 13 项。关卡专册同步房间目标、E 键、单窗口跳过、重试与终局报告，美术专册同步三维与 HUD 的边界、音频状态及有条件的资源入库。路线图标明独立复审及后续授权状态。[决策记录](DECISIONS.md) · [创意池](IDEA_POOL.md) · [关卡设计](LEVEL_DESIGN.md) · [美术规范](ART_DIRECTION.md) · [开发路线](ROADMAP.md)

本版确定三首目标音乐的职责，并将逐曲授权、成对加载、静默回退和历史版本恢复列为正式制作与交付要求。实际音源、使用依据和试听均待核验。专册分别登记 80 个只具组级覆盖的编号、110 条本轮逐号摘要，保留旧风险和来源缺口。ARC-01～20 的静态检查见[测试日志](TEST_LOG.md)。本轮未制作资产、运行游戏或改动独立原型。

本次归档仅本地，独立提交题名为 `docs: finalize P1.7 UI and audio design for GDD v0.8`，按新增专册可用 `git log --diff-filter=A --format=%H -- docs/UI_AUDIO_DESIGN.md` 定位。未推送 GitHub。P1.7.13-D 待独立复审，P1.8 及 P2～P7 待单独授权。

## 2026-12-04 · P1.7.13-C 同步与 P1.7.13-D 独立复审

C 阶段已将九份 Markdown 的归档提交从 `b7b2e313d8c590176920c13f65191c9896bf2800` 快进推送至正式 GitHub main。D 阶段，ChatGPT 通过 GitHub 连接器复审了固定提交 `fc0851d8af68d61cc5456904b8294582f1fb35eb`。用户确认复审通过，无阻塞性设计问题，P1.7 主体设计无需返工。本阶段策划归档完成，GDD 维持 v0.8，策划中，尚未冻结。[受审提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/fc0851d8af68d61cc5456904b8294582f1fb35eb) · [复审记录](TEST_LOG.md)

本次在路线图与两份日志登记结果，同步订正 GDD、UI 与音频专册、美术规范各一处交接状态。ChatGPT 的远程只读复审无法观察本地未提交文件。Codex 在补记前实查本地 HEAD、origin/main 和 GitHub main 均为受审提交，暂存区为空，工作树仅有原先的 project.godot 插件启用差异，文件哈希见测试日志。P1.8 待用户单独启动。

## 2026-12-05 · P1.8.7-B GDD v1.0 本地正式归档

北京时间 12 月 4 日开始核对，5 日完成归档。用户与 ChatGPT 已确认 P1.8.1～6 及 P1.8.7-A，授权范围为本地定稿、FZ-01～24 静态检查与独立本地文档提交。正式仓库为 [FreeGiv1ng/NieR-Panda](https://github.com/FreeGiv1ng/NieR-Panda)，分支 `main`。开始时本地 HEAD、origin/main、实际远程 main 均为 `e4cb12fdbe8850acf1972636b63ae9b2b4638b7e`，分歧 0/0。索引为空，非忽略未跟踪文件为空，十二份授权文档均无未提交改动。

| 改动文档 | 本次归档内容 |
| --- | --- |
| [GDD](GDD.md)、[决策记录](DECISIONS.md)、[创意池](IDEA_POOL.md) | v1.0 冻结十二需求域、Must、16 项 Should、11 项 Could 和 Won't。新增 DEC-092～102 共 11 条，保留此前 91 条定义。保留 31 个 IDEA 与原变更历史，修改 13 条现行状态或关联，补记取舍。D01～D09 留给相应责任阶段。 |
| [关卡设计](LEVEL_DESIGN.md)、[美术规范](ART_DIRECTION.md) | 保留四区九房卡、坐标、时序及正式阵容。F 支线纳入，最终根直接关联 F。未领 F 的 5 HP 路线仍须验收。S-V03 和额外组合延期。美术分别核算 15 类核心造型和 16 个功能实体实例，列明死亡解体、逐级净化与条件细化。 |
| [UI 与音频](UI_AUDIO_DESIGN.md) | 三首原音各一条运行音轨，Esc 连续、逐曲授权与加载回退。部分替代 DEC-090、091，修订 MUS/ATV 和 UAW 的现行覆盖，保留数字合成音效、环境音和动态混音。实际许可待核。 |
| [开发路线](ROADMAP.md)、[协作规范](../AGENTS.md)、[Git 工作流程](GIT_WORKFLOW.md) | P2～P7 六阶段 36 主批，P4-G 六项内部任务，十二域逐项映射。明确分批授权、批次／阶段验收、G0～G3、范围变更、候选及最终交付的干净 Clone 与历史恢复。 |
| [原型报告](PROTOTYPE_REPORT.md)、[测试日志](TEST_LOG.md)、本日志 | 追加 21 项未结风险的复验阶段及延期子项，保留历史实验原文。记录本次 FZ 对象、方法、观察及证据边界。未制作资产或运行 Godot、Blender、独立原型。 |

本地归档提交题名为 `docs: finalize GDD v1.0 and freeze development scope`。在正式仓可用 `git log -1 --format="%H %P" --fixed-strings --grep="docs: finalize GDD v1.0 and freeze development scope" main` 取得本次记录与父提交的完整 SHA，再按该 SHA 检查文件树。此版本仅本地，未推送。原有 `project.godot` 插件差异留在工作树，直接核验的原型 HEAD、状态及配置哈希见[隔离记录](TEST_LOG.md)。

P1.8.7-C 的 GitHub 同步待用户单独授权。P1.8.7-D 独立复审及 P1.8.7-E 最终状态补记尚未开展，P1 最终归档待 C～E。P2～P7 仍待单独授权。独立复审应以本次固定提交为对象，先读 GDD、ROADMAP、DECISIONS、IDEA_POOL，再按 FZ 表核对三份专册、原型风险交接、日志及协作规范。

## 2026-12-05 · P1.8.7-C～E 同步、独立复审与 P1 结项

P1.8.7-A 完成最终策划确认。B 完成本地归档，FZ-01～24 静态验收通过。C 经授权将正式 GitHub `main` 从 `e4cb12fdbe8850acf1972636b63ae9b2b4638b7e` 正常快进至 `a480868cecab6f15eaa448f7fbfaebae8f5366b6`。同步后远程、本地 HEAD 和 origin/main 一致，领先 0、落后 0。[C 同步的受审提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/a480868cecab6f15eaa448f7fbfaebae8f5366b6)

D 阶段，ChatGPT 通过 GitHub 连接器复核该提交及其相对父版本的文档差异。用户确认独立复审通过，未发现阻塞性设计问题，GDD v1.0 主体策划无需返工。[复审范围、证据边界及 E 静态检查](TEST_LOG.md)

E 阶段在路线图和两份日志登记最终结果，订正 GDD、美术、UI 与音频三份文档的现行交接状态。P1 游戏策划与 GDD 阶段正式完成，版本保持 v1.0，首版制作范围正式冻结。P2 三维视觉原型及其首批 P2-A 待用户单独授权，P3～P7 各阶段亦待授权。[开发路线](ROADMAP.md)

## 2026-12-05 · P2-A 工具链首轮实施（部分完成，仅本地）

本批按用户授权执行 WB-01。复用本机 Blender 5.3.0 与 Godot 4.7.2，以离线脚本制作微倒角立方体、黑白分件和圆柱。可编辑源文件、生成脚本和经解包验证的备份保存于仓外 NieR-Panda-Art。正式工程新增三个 GLB、导入设置和隔离检查场景。D02 已登记实际设备，字体与单轨音频准备见批次记录。[首轮报告与变更清单（公开归档）](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md)

候选 Blender MCP 2.5.0 的原配锁文件未通过依赖安全审查，停在安装前。Godot 原生 MCP 已在主场景回归。编辑器自动重写的工程设置已恢复到实施前文件散列。当前为首轮部分完成、待用户及 ChatGPT 独立复审；批次门禁与后续阶段授权仍待决定。[候选审查（公开归档）](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md)

## 2026-12-05 · P2-A-R1 固定依赖修复与原生 MCP 补测

在仓外独立 CPython 3.14.5 环境保留服务端 2.5.0，修订八项依赖、锁定并审查 32 个 Windows wheel，离线安装后 pip check 通过。通过 Codex 原生客户端修改试件副本材质，保存、导出并验证其在 Godot 中的实际渲染；同一客户端完成两 MCP 共存与 Blender 停服重连。首轮稳定资产和复审包保留。P2-A 八项技术自测现已通过，正式验收与归档待用户及 ChatGPT 独立复审。仅本地。[R1 综合报告（公开归档）](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md)

## 2026-12-05 · P2-A.6 正式验收归档

用户接受首轮及 R1 成果、综合独立复审结论和受控 Blender MCP 的剩余风险。DEC-103 确认受控交互、离线重建两条工具路线、GLB 交换约定及 D02 开发机。正式归档收录三组稳定试件、隔离检查场景、R1 材质对照工程及可公开的原始测量和截图。仓外美术源可按已核散列恢复。P2-A 已结项，P2 仍在进行中，P2-B 待单独授权。[归档与证据索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md) · [制作手册](ART_PIPELINE.md)

DEC-104 自本批起将正常制作批次的归档、审查、精确暂存、提交和向正式 main 快进推送纳入统一授权。每批有具体限制时以该次授权为准。ChatGPT 在同步后复核固定提交，必要修正按授权范围回归并补充同步。一般复审结果随下一批归档，一级阶段结项时核齐。[决策](DECISIONS.md) · [协作规范](../AGENTS.md) · [Git 工作流程](GIT_WORKFLOW.md) · [开发路线](ROADMAP.md)

本次将工具链与对该归档首次生效的流程作为一笔提交，父基线为 `99f1817215b14079c226250fabd147ef040aabec`。归档前，正式仓库 HEAD、origin/main、GitHub 直接查询结果相同，暂存区为空。固定版本可用 `git log -1 --format="%H %P" --fixed-strings --grep="art: archive accepted P2-A toolchain and batch workflow" main` 定位，精确变更清单可用 `git show --name-status <该提交>` 读取。推送后的三方 SHA 在本次交付回执核对；最终远程归档复核待 ChatGPT 执行。

## 2026-12-05 · P2-B 代表性 M 房与画面基准

P2-B 从 P2-A 的固定提交 `01b75ff640bfdf991b8c924ff335ae4730164e45` 开始。ChatGPT 对该 P2-A 远程提交的最终独立复核通过，无需修正，本批随档补记。[P2-A 验收记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-a/ARCHIVE.md)

WB-02 在独立场景搭建了一间净尺寸 21×17 的 M 房。地板按世界坐标绘制格线，74 个不透明墙块与 6 个斜纹门禁共用 P2-A 自制倒角网格。房间底座、两端门槛及三组场外几何由脚本生成。WB-09、WB-10 在同一场景接入固定透视、等比内容区、五格生命与连续能量条、断开十字准星及可切换的显示试样。[场景入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_b/inspection.tscn)

用户和 ChatGPT 接受首轮地板、墙体、门禁、场外密度、基础光照和 HUD。首轮暂留 60°，另取得 68° 对照。随后调整 M 房至 68°、垂直 FOV 34.5°，镜距 36，目标 (0,0,1.9)。用户查看最终实景后确认画面通过。两轮参数和截图分别留存，贴墙盲区继续复验。场景资产达到 Visual Verified，正式玩法集成和最终验收留给对应阶段。[首轮观察](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-b/FIRST_LOOK.md) · [最终实景](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-b/final/room-closed.png)

人工焦点专项从用户实际 Alt+Tab 操作取得失焦、获焦、恢复首击及松开后的采样。工程记录另保留首轮 Win32 采集的证据缺口，以及最终机位的窗口回归。ChatGPT 已复审首轮本地材料，P2-B 固定远程提交仍待独立复核；下批实施须单独授权。[测试日志](TEST_LOG.md) · [P2-B 归档与证据索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-b/ARCHIVE.md)

## 2026-12-05 · P2-C-R1 弹丸艺术修订（仅本地）

用户首轮反馈要求去掉白弹深色边框、重作 Y/N 发光体积，并取消 N 弹环纹。R1 保留实体尺寸、短尾、高度、速度和正式机位，改用浅色受光切面、亮橙核心与暗紫球面，两种敌弹有独立于主体判定的轻微外晕。首轮实拍与采样保留，CLEANER 和普通敌人模型沿用首轮资产。第二轮用户艺术验收待定。[同机位修前修后与实景](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/r1/README.md)

## 2026-12-05 · P2-C-R2 三弹统一自发光（仅本地）

用户复看 R1 后确认统一的自发光方向。本次将三弹主体切换为独立于场景灯光的空间材质，白弹采用中性高亮、局部 HDR 峰与同轴渐隐外晕。Y/N 继续使用共享球网格，采用暖橙及深紫固有渐变。三类弹体尺寸、高度、轨迹和参考判定沿用 R1，三版实拍均留存。当前等待用户第三轮艺术验收。[R2 实景、改灯与动态对照](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/r2/README.md)

## 2026-12-05 · P2-C.6 实体与弹丸艺术验收及正式归档

用户完成第三轮实际艺术验收，接受 CLEANER 的三角翼主体、长方体＋四棱锥、圆柱、球形病毒核心三族、N04-S 黑体与白锥分件，以及 R2 三类弹丸。用户实看近墙表现后接受当前结果，无补充修订。以上资产在隔离 M 房达到 **Visual Verified**。正式玩法接入、合法接触边界与混合战斗验收留至后续批次。[三版实景及资产索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/ARCHIVE.md)

DEC-106 将三类弹丸统一为保留深度遮挡的 Unshaded 实体。玩家弹使用高亮白色 45° 方截面和短尾，取消黑色描边。Y 为明亮暖橙球，N 为较暗的深冷紫球。AS-S03 沿用编号，由 N 弹表面环纹改为 N 弹材质与局部辉光。GDD 保持 v1.0，美术专册同步 BL-01～09、资产职责、发光层级与 RVT-03，路线图登记五项待复验风险。首轮、R1、R2 实拍和仓外修前可运行资源保留。[正式决定](DECISIONS.md) · [现行美术规范](ART_DIRECTION.md) · [后续责任](ROADMAP.md)

Codex 核对用户审看的 R2 副本，完成原始像素、散列与干净导入运行回归。ChatGPT 已阅读三轮本地报告及用户提供的画面，认可美术方向。P2-B 固定提交的最终远程独立复审已通过，P2-C 固定远程提交仍待 ChatGPT 独立复审。P2-D 待另行授权。[P2-B 复审补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-b/ARCHIVE.md) · [原始证据复核](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/final/evidence-check.json) · [运行回归](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-c/final/regression.json)

## 2026-12-05 · P2-D 首轮动态特效试制

P2-C 固定提交 `c41bb66a6e0f8cd96a4fdd1929f2f7704a72f324` 已通过 ChatGPT 最终远程独立复审。启动时本地 HEAD、origin/main 与直接查询的远程 main 一致，暂存区为空；AGENTS.md 的交接说明和 project.godot 的本机插件启用项为原有差异。冻结原型 main 的 HEAD 为 `6bd2361a9757a13745848a8b0cc341e8ef0e304b`，制作前后均为干净工作树。

在继承 P2-B M 房的独立场景中加入四类可重用三维特效，复用 P2-C 原模型与 R2 弹丸。CLEANER 六分件用于 0.18 秒连续抽离闪避和 0.72 秒独立死亡解体。采集 15 段原生视口实拍、原速与四分之一速对照；延长综合展示至 2.30 秒并重新验证自然回收。正式工作树原先缺少四份 P2-C GLB 导入缓存。核对源资产及导入设置散列后，从同版本干净导入补全缺失的本机缓存，并实启工作树测试场景。正式主场景和既有模型、弹丸、房间均沿用 P2-C 基线。首轮技术自测完成，已交用户艺术验收。GDD v1.0 范围沿用，DEC-106 仍为最新正式决定。[首轮记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/FIRST_LOOK.md)

## 2026-12-05 · P2-D.6 动态特效艺术验收与正式归档

用户实际观看首轮动态展示，接受 CLEANER 数据抽离式闪避、瓦解与高频反馈、三格门禁、安全生成重组、定向传输及区域离场抵达、CLEANER 专属死亡解体，并接受当前有限并发下的危险可读性。用户没有补充修改意见，归档沿用其观看的传输尺寸、亮度、颜色和粒数。DEC-107 记录正式采用的方格遮罩、共享三维碎片及其适用范围。AS-S01、AS-S08 与 FX-A 的代表性试件在隔离 M 房达到 Visual Verified。GDD 维持 v1.0。[统一复审入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/ARCHIVE.md)

P2-C 固定提交 `c41bb66a6e0f8cd96a4fdd1929f2f7704a72f324` 已通过 ChatGPT 最终远程独立复审，无需修正。ChatGPT 已读 P2-D 首轮报告、闪避关键帧和实际动态展示，初审认可制作方向。P2-D 固定远程提交的最终独立复审待执行，P2-E 待单独授权。[开发路线](ROADMAP.md)

## 2026-12-05 · P2-E.1 四房型首轮送验

正式 `main`、本地 HEAD 与实时 GitHub 分支核对至 `88aedfc13d9c575946beecfa29f545acfca1da6e`。P2-D 用户艺术验收与归档据正式记录确认；仓内仍待补记该固定提交的独立复审结论。P2-E 已获启动授权，本轮只实施 E.1。开工时已有的 AGENTS.md 与 project.godot 本机配置改动独立保留。

E.1 新增[四房型查看入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/scenes/visual_tests/p2_e/inspection.tscn)。复用 P2-B 同一房间生成器、材质、灯光、显示视口及 HUD，按净长宽生成 S/M/L/XL。M 使用 DEC-105 最终镜头，其余三房试用相同 68° 与垂直 FOV，按深度拟合机距；60° 供同 FOV 的临时对照。P2-C 的七种实际资产可切换综合、近墙、边角和原速运动布置。整理真实 GPU 原图与样点，近墙机体仍有局部遮挡，大房的尺度与可读性已交用户实看。[首轮验收材料与复现方法](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/rooms/FIRST_LOOK.md)

本轮停在艺术验收，成果仅本地。后续 E.2～E.6 和 P2-F 按各自授权启动。

## 2026-12-05 · P2-E.1 四房型验收与 R1 敌弹尺度归档

用户实际接受四房构图、XL 战斗信息尺度与近墙遮挡，无补充意见。ChatGPT 完成 FIRST_LOOK 及附图的材料初审，无阻塞；初审未运行 Godot、未审读全部源码及底层检测、未独立验证原速。用户随后授权按黑球实际直径的 75% 放大敌弹，并明确 N 继承 DEC-106 深冷紫无环纹。R1 画面由 Codex 实测，按授权与首轮验收合并归档。四房机位和敌弹修订分别记录为 DEC-108、109。[验收分工与复审入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/ARCHIVE.md)

黑球 D=1.18 格，Y/N 共用网格从直径 0.40 改为 0.885 格。P2-C/D/E.1 引用及展示用的几何接触、遮挡与间隙测量随新主体校正；新旧同轨迹对照保留原中心距。新增 XL 有限混合视觉试件，归档四房原像素、原速与贴墙证据。已核对 GDD v1.0、关卡与美术规范；正式 P3 判定只记约束，射速、伤害及资源经济沿用冻结设计。P2-D 固定提交独立复审结论仍待仓内补记。E.1 下一步为固定提交独立复审。

## 2026-12-05 · P2-E.1 固定提交复审补记

E.1 固定提交 dde97ca900a9733c5ef41a96f514feb0445c4b1f 已获 ChatGPT 独立复审通过，确认作为 E.2 开工基线，唯一父提交为 88aedfc13d9c575946beecfa29f545acfca1da6e。P2-D 固定提交结论仍待单独补记。E.2 已获首轮试制授权。[E.1 复审补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/ARCHIVE.md)

## 2026-12-05 · P2-E.2 PANDA CORE 首轮送验

完成 AS-C05 的仓外可编辑源、GLB、五组运行分件及独立 XL 查看场景；使用外部测试参数切换五种姿态、来源和三香尖。B05 以三条已锁路径重放三轮九弹。完善握持几何与保护传输的原像素对比度。首轮保留实际 4 格球核，正后方相切及部分圆外样位的玩家可完全被遮挡，已提交分方向测量与 3.6 格临时尺寸对照。用户尚待实看，ChatGPT 材料初审待执行。本次成果仅本地。[查看入口、证据及待决问题](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/FIRST_LOOK.md)

## 2026-12-05 · P2-E.2-R1 球核尺度与失稳送验

用户实际观看 E.2 首轮并确认保留熊猫持香造型、正常／保护／解保与 B05，认为 4 格主体过大并接受后方盲区；ChatGPT 初审认可造型与 B05，提出失稳增强与盲区风险。DEC-110 记录 3 格目标及 P3 复验边界。由首轮可编辑源生成独立 R1 版本，沿原地面根点同比缩小五组分件；增强球冠裂纹并加入两处静态局部错位。保护传输对齐新球心，B05 将展示前伸从 2.20 改为 1.65 格。R1 仅本地，用户实看和 ChatGPT 材料复核待执行。[R1 送验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/r1/REVIEW.md)

## 2026-12-05 · P2-E.2 PANDA CORE 正式归档

用户已实际接受 R1 三格球核和增强后的第三阶段失稳，无其他修改要求。首轮接受的正常、保护、解保、B05 及后方盲区继续有效。ChatGPT 独立材料复核通过。按 DEC-110 更新 GDD v1.0 和关卡配置中的旧试制尺度，保留历史来源。归档含运行 GLB、视觉查看器、检测脚本、首轮与 R1 证据。可编辑源与建模脚本按美术管线保存在仓外。E.1 固定提交通过的结论随本批补记，P2-D 独立结论仍待来源，E.2 固定提交独立复审待执行。[工程与验收记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/ARCHIVE.md)

## 2026-12-05 · E.2 远程同步与 E.3 首轮本地送验

E.2 归档的唯一父提交为 dde97ca900a9733c5ef41a96f514feb0445c4b1f，79 个变更文件已快进推送至正式 main。本地 HEAD、origin/main、GitHub 实时 main 均核对为 b87d9a6905d10149e7090b3e7ad5e27513a5fe8b，E.2 固定提交独立复审待执行。[GitHub 固定提交](https://github.com/FreeGiv1ng/NieR-Panda/commit/b87d9a6905d10149e7090b3e7ad5e27513a5fe8b)

E.3 在该提交之后单独制作，成果仅本地。以整数格心生成五模板，用共享地面材质、贴地菱形及区域碎片表现三类感染。查看器提供 R2、R3、B 房布置及格心、整区、递归、再感染的独立试件。采用 0.28 秒连续圆和外部预设时间线。三段原速视频、原像素裁片及检查记录已送验，等待用户观看与 ChatGPT 材料初审。[首轮入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/FIRST_LOOK.md)

## 2026-12-06 · E.2 固定提交复审补记与 E.3 正式归档

ChatGPT 已核验 E.2 的固定提交 b87d9a6905d10149e7090b3e7ad5e27513a5fe8b、唯一父提交和 79 个变更路径，并检查模型、状态、B05、相关脚本及检测记录。正式工程基线通过，无强制返工。P2-D 固定提交独立复审仍待可追溯来源。[E.2 独立复审](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/boss/ARCHIVE.md)

E.3 五项首轮画面均获用户实际接受，无追加修改。ChatGPT 对送验包的独立材料初审通过。按 DEC-070 规则归档三类材质、区域与锚点、连续圆形脉冲、净化、依赖传输和再感染视觉，以及查看器、检测脚本和原速证据。保留首轮送验原件，4.5 格半径继续用作原型参考，E.3 固定提交独立复审待执行。[E.3 归档与风险](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/ARCHIVE.md)

## 2026-12-06 · E.3 远程同步与 E.4 首轮本地送验

E.3 归档提交 095f7fc93b6ed8279debe5ba6e27017bca079527 的唯一父提交为 b87d9a6905d10149e7090b3e7ad5e27513a5fe8b。56 个变更文件包含 E.2 固定复审补记、E.3 运行资产、检查与首轮证据。本地 HEAD、origin/main、GitHub 连接器与直接查询远程 main 一致，E.3 固定提交独立复审待执行。[E.3 固定版本](https://github.com/FreeGiv1ng/NieR-Panda/commit/095f7fc93b6ed8279debe5ba6e27017bca079527)

随后在本地制作 E.4 六类程序化功能实体，共用分件和材质，配置可表达 14 个 Must 与两个首版 Should 实例。九项试件覆盖 R1 三文件、修复侧舱、CP-03、休整区、R5 守护与连续供能、CORE ACCESS、单向传输和 XL 遮挡。P2-D 的三类碎片事件与 E.3 状态在外部时间线上复用。预览后保留感染文件的浅色纸边和折角，复核检查点与出口的关联并重采。成果暂留本地，待用户实际艺术验收与 ChatGPT 材料初审。[首轮送验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/FIRST_LOOK.md)

## 2026-12-06 · E.3 固定提交复审补记与 E.4 正式归档

ChatGPT 通过 GitHub 完成 E.3 固定提交独立复审，确认提交、唯一父版本、56 个变更路径、DEC-111、E.2 复审补记、关键脚本及资料一致性。接受 095f7fc93b6ed8279debe5ba6e27017bca079527 为 E.3 正式工程基线，零阻塞项、零必要修订项，无须 R1。P2-D 原固定提交复审仍待独立可追溯来源。[E.3 复审范围](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/infection/ARCHIVE.md)

E.4 用户实际接受全部五项，无追加修改；ChatGPT 独立材料初审通过。按 DEC-112 归档六类模型、共享材质、事件、查看器、检查工具与首轮原件，涵盖 AS-F01～06、16 个实例职责、FX-F 对应反馈及 R5 供能范围。E.4 固定提交独立复审待执行，E.5 首轮另行制作。[E.4 归档与复审入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/ARCHIVE.md)

## 2026-12-06 · E.4 同步及 E.5 首轮空间组合

E.4 归档提交 ac1256f393e3428952bc35eff481106732f31fa4 以 095f7fc93b6ed8279debe5ba6e27017bca079527 为唯一父提交，共 69 个变更路径。向正式 main 快进推送后，本地 HEAD、origin/main、远程 main 和 GitHub 连接器返回的 SHA 一致。E.3 固定复审补记随该提交归档，E.4 固定提交独立复审待执行，P2-D 继续等待原独立复审的可追溯来源。[E.4 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/ARCHIVE.md)

E.5 单一查看器按房卡组装九个战斗房和五处代表性连接／安全空间，从已归档资源实例化房间、敌人、三类弹丸、Boss、感染及功能实体。R5 使用朝向节点的黑色长方体 N01；R4 与 R6 的白色网罩只套真实保护对象。局部试拍后，小目标采用已验证的冷灰传输片与适配的罩网密度。导出四段短片、全幅、原像素取样及配对证据。剧情区仪器与 R6 的 P-03 在房卡未定点时采用示意安装，保留 P3 与 P2-F 边界。此次 E.5 成果仅本地，待用户与 ChatGPT 首轮审阅。[运行方法与送验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/composition/FIRST_LOOK.md)

## 2026-12-06 · E.4 固定提交复审补记与 E.5 正式归档

ChatGPT 通过 GitHub 对 E.4 固定版本 ac1256f393e3428952bc35eff481106732f31fa4 完成独立复审。六类模型职责、实例与功能关系、通路和供能几何、37 件首轮材料及六段影片均与该版本对应。零阻塞项、零必要修订项，无须 R1。P2-D 原固定提交仍待自身独立复审的可追溯来源。[E.4 固定提交复审](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/functions/ARCHIVE.md)

E.5 用户实际接受九房、特殊病毒与感染网络、守护供能、Boss 战场、连接空间与功能实体五项，无追加修改。ChatGPT 独立材料初审通过。按 DEC-113 归档共享资源配置、外部事件试件、查看器、检测脚本及首轮原件，无须 R1。E.5 固定提交独立复审待执行。P2-F 接续画面可读性与高密组合，P3 接续真实移动和危险轨迹的公平性。[E.5 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/composition/ARCHIVE.md)

## 2026-12-06 · E.5 远程同步与 E.6 阶段归档

E.5 正式提交 `861605169e832e5f0d4b4a63a4f570442d0046d7` 的唯一父提交为 `ac1256f393e3428952bc35eff481106732f31fa4`。85 个变更路径含 E.4 独立复审补记、E.5 组合与 DEC-113。快进推送后，本地 HEAD、origin/main、远程分支及 GitHub 连接器四处一致，随后启动 E.6。[E.5 固定差异](https://github.com/FreeGiv1ng/NieR-Panda/commit/861605169e832e5f0d4b4a63a4f570442d0046d7)

E.6 建立独立阶段索引，汇总五批实际验收来源、冻结资产与制作来源，逐批追溯 194 件原始证据。新增干净副本回归工具和资源／混合场交互探针。工程与证据检查无阻塞项。E.5 及 E.6 的固定提交独立复审待执行，P2-D 原固定复审留待单独补证。P2-F 的高密视觉、帧时间及合法音频样本已列入待验清单，待另行授权。[阶段矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md) · [清单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/phase/RISKS_AND_HANDOFF.md)

## 2026-12-06 · P2-E 最终独立复审补记

按用户转交的 ChatGPT 固定提交结论补记 E.5、E.6。E.1～E.6 复审齐备，接受 `1e2497c73dec7cf669f8b125503c1c05658010b1` 为阶段综合归档基线。更新组合归档、阶段与资产清单、风险交接、美术规范及路线。原始证据沿用固定版本。P2-D 原固定提交仍待单独复审。用户授权在本次文档同步后启动 P2-F 首轮五项验证，F.6 最终归档与 P3 另候授权。[阶段结论](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md)

## 2026-12-06 · P2-F 首轮本地工程与送验

从 A 部分纯文档提交 `b6dd82c5567a3b735a500474c667ea1585a0b0dc` 开工。新增固定镜头的五档压力查看器、正式参考／合成 Boss、并发及分层削减试件、窗口输入探针和原创单轨测试音。取证、测量与旧版回归从固定工程导出后分别执行。F.3 首次空房试次发生意外切档，保留数据后隔离查看器输入，并为每帧增加场景、档位及窗口状态检查。目标机外部 3D 程序退出后补取空房及单弹对照。另以默认 VSync 复验正常 60 FPS 设置。保留冻结资产、机位和原有本机工作区差异。F.1～F.5 成果仅本地；F.6、P2 结项及 P3 继续按独立门禁办理。[首轮入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/FIRST_LOOK.md) · [RVT 矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/RVT.md)

## 2026-12-06 · 补记 P2-D 固定提交独立复审

P2-D 固定提交 `88aedfc13d9c575946beecfa29f545acfca1da6e` 于 2026-12-05 UTC 通过 ChatGPT 独立复审，无必改项。据用户确认的原复审结论，更正 P2-D 正式归档、路线及 P2-E／F 交接状态。[P2-D 正式归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-d/ARCHIVE.md)

## 2026-12-06 · P2-F 首轮独立材料复核与 R1 授权

用户转交 ChatGPT 对 247 件首轮材料的独立复核结论。F.1/F.2 未发现必要美术返工项，F.4 自动化通过，F.5 样本经独立再生成后逐字节一致，基础技术记录通过。用户实看、物理操作及试听待验。复核确认 F.3 代表档锁 60 时两组 P95 超标，本轮仅开展两种负载、三种配置的帧时间专项。补明首轮 VSync 开关各自的 GPU 观测，保留首次最小化失败试次与首轮原包。[首轮入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/FIRST_LOOK.md) · [帧时间复核](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/PERFORMANCE.md#首轮独立材料复核) · [R1 报告](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/r1/REPORT.md)

## 2026-12-06 · P2-F-R1 帧时间专项本地交付

在独立运行副本中加入采集探针，沿用首轮 XL 基本环境与 25～40 枚弹参考档。两档各测三种配置，各三轮，合计完成 18 个试次。逐帧记录引擎墙钟与绘制信号，核对试件和配置，并另行采集窗口线程、后台进程和整卡遥测。全部固定运行文件和试件通过运行后散列核对。两种负载的 12 个限 60 试次均复现 P95 超标，F.3 继续技术阻塞。首轮原包与 R1 报告、原始序列及复算工具一起仅本地送验，后续处置待用户决定。[R1 专项报告](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/r1/REPORT.md) · [逐次结果](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/r1/RESULTS.md)

## 2026-12-06 · P2-F-R1 用户决策与人工验收准备（仅本地）

“F.3 按原始指标复验，限 60 时 P95 未达标；用户评估 R1 证据后接受该已知风险，解除本阶段阻塞。” 已以 DEC-114 登记。原门槛继续适用，专项止于 R1，PV-RISK-011 的正式负载与长期资源回收由 P6-C 验收。核对本地 HEAD、origin/main 与 GitHub 实时 main，均为 `b6dd82c5567a3b735a500474c667ea1585a0b0dc`。P2-D 原固定提交独立复审通过及 E.1～E.6 固定复审结论已核齐。[DEC-114](DECISIONS.md#dec-114) · [P2-E 状态索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-e/PHASE_REVIEW.md)

新菜单共用一次导入的固定基线副本，复用 XL／Boss 与并发查看器。人工输入查看层显示诊断射向、点击计数及窗口状态；试听查看层共用原播放器，支持内置、获准外部副本和双缺失静默。已集中编制用户填写清单。F.6 处于归档准备，等待真实艺术、物理鼠标及试听结论。[双击入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/P2-F-Review.cmd) · [人工验收单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/USER_REVIEW.md) · [准入矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/RVT.md#f6-准入状态)

## 2026-12-06 · P2-F 视觉人工反馈

已将用户对 V1～V4 的通过结论登记至[人工验收单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/USER_REVIEW.md)与[F.6 准入矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/RVT.md#f6-准入状态)。

## 2026-12-06 · P2-F.6 最终归档与 P2 移交

用户反馈「全部通过了。进入 F.6。」已按原编号记录 V1～V6、M1～M6、A1～A7 共 19 项通过。F.6 完成工程归档，P2 主体工作完成，最终固定提交独立复审待执行。P2-D 原固定提交的通过结论随本批同步，P2-E 六批固定复审记录已核齐。[人工验收单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/USER_REVIEW.md) · [阶段索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md)

按 DEC-114 保留首轮与 R1 的原始数据、失败试次及超限判定，P6-C 接续正式负载、帧稳定性及长期资源回收责任。原始采集脚本随冻结包保留，公开 R1 运行器从工程所在卷定位同版 Godot，仍可用 `--godot` 指定。对本批证据、试件和工具设置逐字节入库，保留其可核对的原始散列。公开材料及仓外复核包的对应关系见[证据索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/EVIDENCE_INDEX.md)。[F.6 归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/ARCHIVE.md) · [RVT 矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/RVT.md) · [DEC-114](DECISIONS.md#dec-114)

## 2026-12-06 · P2 最终固定提交复审通过，阶段结项

据用户转交的 ChatGPT 独立复审结论，P2-F.6 受审提交 `179aabf07e2377d2dc8e31219a9c37fba470a415` 通过，零阻塞项、零必要修订项。该提交定为 P2 最终工程归档基线，P2-A～F 均已完成相应验收及固定提交复审，P2 正式结项。此次仅补记阶段索引、F.6 归档、RVT、路线、决策及开发／测试日志。P2 结项后，用户已授权 P3 启动及 P3-A 工程批次。[P2 总归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md) · [F.6 复审记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2-f/ARCHIVE.md)

## 2026-12-06 · P3-A 正式工程架构基础

以 P2 结项和本批授权的纯文档提交 `d65655f856e89d31576acc381b2b3650bdf86ca9` 为父基线。A-I～III 连续实施。F5 进入默认 R1（M）静态房间，沿用 P2 的环境、相机与 CLEANER，通过独立会话持有配置副本、房间、种子、代次与物理时钟。旧 P2-B 房间在原路径继承共享环境，保留历史查看器诊断接口。九房仅接入空间配置。[工程架构](GAME_ARCHITECTURE.md) · [资产继承](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/ASSETS.md)

已修正测试脚本弱引用类型推断及步末时刻舍入，并补齐有效的原生入口截图。在 D02 完成 P3A-01～15 对应技术验收、前序查看器回归与短时性能取证，保留失败原件。本批无需用户专项实玩，ChatGPT 固定版本独立复审待执行。后续玩法由 P3-B 起按批授权。[完整矩阵与复现](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/README.md) · [D02 基准](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/bench/README.md)

## 2026-12-06 · P3-A 独立复审补记与 P3-B 工程交付

ChatGPT 接受 P3-A 固定提交 `4ba2b0d0e10300c31fa879be8163696eef6f0621`，P3A-01～15 通过，零阻塞、零必要修订。性能结论限于起始基准。用户授权 B-I～III 连续实施、归档并快进同步至正式 main。[复审范围与限制](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/README.md)

正式 R1 接入 CLEANER、独立球形移动体、WASD 加减速、鼠标即时地面投影、平滑表现转向和断开十字准星。房间从原视觉墙格合成静态墙段与门段，独立测试场景可按 1～4 切换四房。B 档维持 7.5/48/56，0.43 格移动半径保留为可调参考。P2 资产 56 件保持原路径及 blob。[工程架构](GAME_ARCHITECTURE.md) · [实际操作入口与矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md)

首轮回放发现持续压角会积存法向速度。修正速度处理及接触行程后，双帧率完整轨迹相同。实窗以普通 Alt+Tab 验证失焦与恢复，并单独归档特殊工具窗保留输入捕获的早期失败。已交付 P3-C 可读取的实际状态；用户手感、ChatGPT 独立复审及 P3-C 授权待办。[运动修订](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/motion/README.md) · [原生窗口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/native/README.md)

## 2026-12-06 · P3-B 结项补记与 P3-C 主体交付

用户确认 P3-B 六项实际试玩全部通过，ChatGPT 接受固定提交 `321e1af0229af131fd139bfe54d5dc6c3fb169f4`，零技术阻塞、零必要修订。用户授权 P3-C 连续实施、归档与快进推送，D03 由用户与 ChatGPT 裁决。[P3-B 复审边界](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md)

每代会话现在拥有独立 CombatWorld。正式输入逐发请求支付许可，使用即时逻辑朝向和原包装 Muzzle，旧玩家运动记录扩展为分段时空路径。白弹及 Y/N 沿用原包装，平面连续扫掠读取真实墙门与部位截面，按实际接触时间结算消弹、离散伤害、保护与失败。五组独立试件可直接操作，另有同轨迹 D03 逐帧对照。[工程接口](GAME_ARCHITECTURE.md) · [验收矩阵与复现](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/README.md)

保留编译、房卡预期和输入注入失败记录。追加跨物理步红测发现同刻出生弹未进入上一段边界的结算，修后对照分步与整段结果；死亡当步的运动玩家与移动目标均收束到致死时刻。技术交付保留 D03、集中试玩和本批固定提交独立复审待办。[战斗修订记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/combat/README.md)

## 2026-12-06 · P3-C-Final

补记 P3-C 主体独立复审与用户五项实玩。双方确认 D03，正式部位命中采用真实初始接触、同刻白优先。实机复现局部 Z=−0.34 的侧射漏判后，黑白部位改用真实闭合凸体与 45° 白弹连续求交，保留三维接触点。原候选、修前事件及曾输出无效见证点的试次均归档。C-Final 单独提交，固定版独立复审待办。[工程与证据](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c-final)

## 2026-12-06 · P3-D 共享能量与主动能力

以 C-Final 固定提交 `d494bc903993b78d9f91f3bceae01b05101338df` 为唯一父基线。每代会话独立持有共享能量，以已结算的逻辑时标衔接输入、支付、实际运动、消弹、伤害与安全离开后的擦弹收益。正式 R1 接入五格生命及连续能量条、0.18 秒闪避与抽离重组、原地 4.5 格净化领域。六组操作试件复用正式系统，PF-006 三种末速可轮换。修复物理步边界同刻闪避仍受伤、按空格后同一步松开 WASD 导致方向改变两项缺陷。[架构](GAME_ARCHITECTURE.md) · [完整验收与复现](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d)

技术交付保留用户集中试玩和两份固定提交独立复审。P3-E 接口仅提供真实脉冲、含边界的圆查询及多个补充供能源取最大值；正式任务、D04/D05 与关卡经济按后续授权处理。

## 2026-12-06 · P3-E 感染、任务及功能基础

从 `c83a55c4a6d33282b7cd5fd4e77f6d8c9e2c3843` 开工。C-Final、P3-D 固定提交独立复审通过，P3-D 用户六项实玩通过；DEC-116 记录 PF-006 A 及三项擦弹资格。前序原始候选和修订证据保留。[前序验收](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-e/prior.md)

正式 R1 使用 P2-E 文件模型及三处 I-05，世界内存记录四区坐标下的格与锚点。真实付费脉冲支持跨墙及依赖净化。任务、源传播、地面伤害、守护弹命中及供能截止进入战斗绝对时间组。受控黑靶、攻击发射器和候选热键仅在独立试件中使用。六组实窗验证和前序回归完成，保留 D04、D05 的实际可观察差异。P3-F 接续所需接口已登记。[工程架构](GAME_ARCHITECTURE.md) · [试玩与证据](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-e)

## 2026-12-06 · P3-F 恢复及持久化

补记 E 固定提交复审和六项用户试玩，按 DEC-117 确认 D04 A。以 CombatWorld 作为生命权威，接入三处 H、F 扩容、动态 HUD、四个主动检查点及单槽事务。正式控制入口与试件共用确认和恢复界面。安全房间替换会话时重新建立账户、运动与任务状态。隔离胜利授权覆盖同槽终局和失败重写。项目的实际教学、房卡与 Boss 部署仍由 P4 接入。[变更接口](GAME_ARCHITECTURE.md) · [P3-F 复现](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-f)

## 2026-12-06 · P3-G 综合技术交付

从独立 P3-F 固定提交 8f546ecd8a034a93d7516a993cc42b97fce2218a 接入 XL 房间的 PANDA CORE 移动阻挡和合法出生处理。新增六组统一试玩、实际芯体路径与像素对照、同一会话的战斗至恢复长链，以及多旋转目标下的真实窗口负载观测。保留冻结资产与现有相机。P4 各项接入契约、候选与未来责任已列入架构专册。[P3 总表](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3/README.md) · [G 工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/README.md)

## 2026-12-06 · P3-FG-Final 检查点与阶段移交

开工基线为 P3-G 固定提交 `c7cb3cda34f13ef5b00180cd0f81d6f413374521`。补记 F/G 主体独立复审、七项用户验收及 DEC-118。F-R01 在现有单槽协议中补充发布失败现场，检查同一 CP-03 的再次确认、取消和跳过。检查点成功确认后的配置能量变动纳入独立资源流水，保留既有 100 能量基线。P3 总索引移交各批固定版本、剩余风险及 P4 接口，本次收束固定提交仍待独立复审。[本批工程记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/README.md) · [阶段裁决](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/review.md) · [P4 接口](GAME_ARCHITECTURE.md#p3-g-移交给-p4-的接口)

## 2026-12-06 · P4-A 八种敌人与统一生成

补记 P3 收束固定版本独立复审通过，完成阶段验收。P4-A 从该基线接入八种正式敌人、真实有限高度盾、规律发射与编组、按代次的初始部署与战中预告、有限复制和普通保护。GameSession 调用既有连续结算器，在真实逻辑时刻处理发射、激活、死亡和任务。修正新生体首轮与有效白弹重叠的顺序、同刻 Y 抵消与净化、转子截止前推、生成等待的最后可用点和可选敌人终态回收。

隔离 F6 提供六组可歼灭阵容；代码、参数、实窗、双率轨迹、历史故障及后续责任一并归档。GDD v1.0 与 P2 冻结资产沿用。用户集中试玩与本批固定提交独立复审待执行。[P4-A 交付索引](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/README.md) · [接入契约](GAME_ARCHITECTURE.md#p4-a-实际接入)

## 2026-12-06 · P4-A-R01 必要修订

ChatGPT 已复审 P4-A 主体固定提交 `0609d4b4318f0e7d40d15346d1ea135070adcd2c`，提出 R01（暂定 BUG-P1）。受审版实测复现了免伤接触改变另一枚白弹去向。修订复用实际抵消配对、部位与保护判定、有效接触和任务完成条件，按同组已确认的存活射手补收真实发射。独立追击体与两射手连续抵消均有对照。对白弹去向能反转玩家终态的循环，保留主体受审版的可观察结果，提交策划裁决。[修订复核入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-final/README.md)

在隔离目录复查 CP-01，并给既有检查点试验主机增加首次发布诊断及干净目录启动支持。历史非注入 CP-01 和 CP-03 仍未归因。两份新增试件、原始观测、干净输入及受影响回归一并归档。验收止于本批，用户六组实玩及修订提交独立复审待执行。[检查点诊断](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-final/cp01/README.md)

## 2026-12-06 · P4-A-R02 同刻终态循环局部回退

ChatGPT 对 R01 固定提交 `c3f1d91c4f5080b364cd35caffe518eeba8dfe8b` 的增量独立复审确认原免伤缺陷已修复，接受 CP-01 有限诊断。用户确认方案 A，已按 DEC-119 归档六组精确预期。以该提交建立的隔离工程复现了整组返回使远处独立目标失血。CombatWorld 改为按真实抵消竞争、普通核心和跨轮获救射手定位循环原因，只延后关联射手。采用原有派发和结算，沿用冻结参数与资产。[正式裁决](DECISIONS.md#dec-119) · [R02 工程与修前修后证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/README.md)

新增真实组合试件，复验原有边界、六组双率、P3 完整轨迹和原画质窗口。P4-A 等待用户六组实玩和 ChatGPT 对 R02 固定提交的独立复审。后续阶段按路线另行授权。

## 2026-12-07 · P4-A-Final 最终验收与归档

P4-A 主体、R01 免伤接触修订、R02 局部回退修订在同一归档入口汇总。ChatGPT 增量独立复审 R02 固定提交 `41ab4118af5e80c837e0f5906f5ff92fb73fff41` 后通过，无新增阻塞性问题。用户在该版本逐项完成六组试玩，全部通过。ChatGPT 同意最终验收及归档，P4-A 结清，无 R03。[三次工程提交与最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/ARCHIVE.md)

用户指出敌人血量偏高，建议降低个体生命并增加敌群数量。DEC-120 将箭头、圆柱、核心三类的 1、3、5 HP 及以箭头为主增加编组记录为 P4-B～G 正式房卡首轮试制基线，须逐房实测并取得用户确认。本次交付限于 Markdown 验收与设计记录，P4-B 待用户明确授权。[平衡方向](DECISIONS.md#dec-120) · [六组结果与用户原话](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/USER_REVIEW.md)

## 2026-12-07 · P4-B 正式教学区及 DATA 前两房

用户从 P4-A-Final 固定提交 `834f366333763b7b1360700b967b682318741bba` 授权 P4-B.1～B.6。F5 接入 T1、LINK-01、T2、系统异常、CP-01、P-01、R1、LINK-02/H-01、R2 和 LINK-03/H-02。在同一扇区内按真实位置通行，进入下一房准备区可回到刚完成的一房，正式交战关闭回返窗口。离开教学区、传输和从实际快照恢复沿用独立教学记录、主动检查点及现有资源协议。[会话与区域接入](GAME_ARCHITECTURE.md#p4-b-区域与会话)

四房以覆盖值试制 DEC-120 的 1 HP 箭头及 3 HP 圆柱。R1 增配两名定点射手，R2 增配一名追击者，保留历史房卡的阵容对照、P4-A 目录与 F6 试件。R1 三文件及 R2 可选危险地面、跨房净化和侧舱修复全部读取正式世界状态。开发期间修正回放记录器清理顺序与首轮试件，并补全门块解体和走廊移动机位下的瞄准刷新。[首轮房卡](LEVEL_DESIGN.md#p4-b-首轮正式房卡) · [开发过程和回放](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/ROUTES.md)

本批工程交付止于 LINK-03 的后续接入口。用户集中试玩和 ChatGPT 对固定提交的独立复审待执行，P4-C 待授权。PV-RISK-011 及 D02 的 P6-C 严格门槛保留，历史 CP-01/CP-03 非注入异常仍未归因。[本批证据、风险及试玩说明](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/README.md)

## 2026-12-07 · P4-B-R01 跨房镜头

ChatGPT 已通过 P4-B 固定提交 `1eeb27440a6c1f2e8e084b05f0f5dd3792aac682` 的独立复审，无新增机制阻塞问题。用户逐项通过六项试玩，总体反馈跨房切换有些晕。按用户授权实施方案 A，在已清房出口、连接和准备区展开限速平移。固定房内机位、原门禁与战斗激活边界沿用主体配置。STORY 的镜距独立调整，并可在对话等候期间收稳。[用户逐项结果与专项入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b-r01/README.md)

先在主体固定对象构建的 Windows 工程采集同一试件与原生窗口画面，再对照 R01。出口边最后一击后连续闪避使 T2、R2 可先于镜头到位开战，保留实测余量及可选取舍。P4-B 最终验收待镜头专项体验和固定修订复审。P4-C 待授权，D05～D07 保持各自阶段裁决。[逐步结果](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b-r01/samples/README.md) · [用户专项复验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b-r01/PLAYTEST.md)

## 2026-12-07 · P4-B 最终归档

用户完成主体六项与 R01 五项实际试玩，ChatGPT 通过两次固定提交独立复审，裁决 P4-B 最终验收通过，无需 R02。DEC-121 记录跨房镜头参数与四房极端连闪取舍。整理本次验收结果、原生窗口试次限制与 P4-C 接手范围，保留原始工程证据。[P4-B 最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/ARCHIVE.md)

## 2026-12-07 · P4-C 感染网络阻断

以 P4-B-Final `2d3c8dba889b5c1f95a25333329fad6f254709f7` 为父基线，将五区 81 格 R3、H-02 后的准备区与北侧四格出口接入 F5。四敌采用 3/3/1/1 HP，房卡覆盖相位。传播从开战起计，HUD 读真实进度，跨房携带地面和滤波状态。失败界面于提交死亡的物理步提供原有重试操作。连续源头与局部治理、回染后失败并恢复 CP-01 均已实测。M→L 两种门边取舍、四敌压力和整线帧时间留给固定提交复审与用户试玩。P4-D 待授权。[工程与风险](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/README.md) · [集中试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/PLAYTEST.md)

### 2026-12-07 · P4-C 最终验收

ChatGPT 完成固定工程独立复审，用户接受四项集中试玩，明确批准 C 归档并进入 D。DEC-122 记录 R3 四敌、8 秒传播、1 秒预警、两条治理路线及门边两种镜头入场的接受范围。P4-C 最终验收与归档完成。[归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/ARCHIVE.md)

## 2026-12-07 · P4-D 复制与保护

以 P4-C-Final `d3898b2500d44bc86098354086c7295a984d71b9` 为父节点，将休整区、可选 CP-02、单向 P-02、R4 和 LINK-04/H-03 接入 F5。首轮三名初始必要身份为两个 5 HP 核心及一个 1 HP 射手，统一部署器按房卡为每个真正激活的 N04 覆盖 1 HP。沿用旧存档协议、原鼠标投影、战斗结算及 DEC-121 镜头。F 正式内容留 P4-F，工程到 R5 接入口为止。P4-D 用户体验及独立复审待执行。[工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/README.md) · [集中试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/PLAYTEST.md)

## 2026-12-07 · P4-D-Final

原三敌版通过五项试玩与独立复审。DEC-123 记录七敌编组及按用户授权直接归档的结论，七敌体验及增量复审留待 P4-E 集中进行。[归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/ARCHIVE.md)

## 2026-12-07 · P4-E 固定时长守护

从七敌 R4 经 LINK-04 步入 R5，有限三批、实体及同弹两案、守护时钟、六段节点及区域供能已接入正式 F5。速杀、拦截、混合与两种真实失败恢复均已实跑。交付边界为 LINK-05，CP-03 与 R6 待 P4-F 授权。八敌预算和两项独立规则仍待集中试玩及裁决。[工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/README.md) · [试玩入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/PLAYTEST.md)

## 2026-12-07 · P4-E-Final

用户整体接受七敌 R4 和 R5，ChatGPT 合并增量独立复审通过。DEC-124 固定七敌 R4、八敌 R5、D05 B 及独立的同弹玩家优先。P4-F 已获授权，止于 CORE ACCESS。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/ARCHIVE.md)

## 2026-12-07 · P4-F 容量、主动检查点与 R6 防线

接通可选 F 与容量节点、CP-03 和 R6，新增七敌房卡和三敌对照。保留真实 R5 守护终态，修复写入 v1 的时钟换算。P-03 重组后交付 CORE ACCESS 安全空间。P4-F 工程、回放和风险已归档，用户试玩和固定提交复审待完成。[工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/README.md) · [试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/PLAYTEST.md)

## 2026-12-07 · P4-F-R01 · 三波守护与独立容量支线

继 P4-F 固定版及用户试玩裁决，R5 现在按 4/5/6 三波保护节点。可直接北行或向东进入 21×17 的 R5-S，清除 5/6 两波后净化并领取 F。新增可对读 v1 的 v2 快照，修正旧守护成功回访的 HUD 残留。保留原六项已通过体验，本轮工程自测完成，两项新体验和增量复审待完成。[DEC-125](DECISIONS.md#dec-125) · [工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f-r01/README.md)

## 2026-12-07 · P4-F-Final

P4-F 完成最终验收及文档归档。用户通过新版 R5 三波守护与 F 独立支线房，无补充意见，继承原版六项通过。ChatGPT 已通过 R01 固定版增量独立复审，无必要 R02。下一工程提交从本归档接续 P4-G。[固定版本、需求与证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/ARCHIVE.md)

## 2026-12-07 · P4-G · CP-BOSS 与 PANDA CORE

以 P4-F-Final `3bf0168b825e6bbec244a2e24517d1614b07c6ec` 为父版。正式入口接入第三座传输以后的战前事务、XL 固定战场、三阶段与五模块、有限附属、全局逻辑净化及同槽完成记录。复核纠正入门位置夹移、重试镜头等待及完成页双率时序。G 工程自测完成，固定提交复审、用户实玩及三项裁决待完成。P4-H 待授权。[工程与证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/README.md) · [专项试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/PLAYTEST.md)

## 2026-12-08 · P4-G-R01 · 密集高速三香与直接记录

继承 P4-G 固定版。B05 保留锁定三线与原预警，从三轮 9 枚、10 格/秒增强至十一轮 33 枚、30 格/秒。四处检查点接入按 E 直接发布和非模态提示，CP-02、CP-03 分别在 P-02 成功传输和 R6 开战封返时登记隐式跳过。落实 D06 穿过、D07 三点持续等待、CORE 移动阻挡半径 1.50 格。按用户授权，工程验证后归档，新增体验移交 P4-H。[决策](DECISIONS.md#dec-126) · [工程证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g-r01/README.md)

## 2026-12-08 · P4-G-Final

主体合并增量独立复审结论通过。用户接受 CP-BOSS 与恢复、三个阶段和 CORE 后方可读性。R01 两项修订通过工程检查，按用户授权直接归档。新版 B05、直接存档、整战难度及胜利体验随 P4-H 实际验收。[固定版本及来源区分](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/ARCHIVE.md)

## 2026-12-08 · P4-H · 逻辑通关整合

接续 P4-G-Final `adf875836f8a938ed738f14b23627870ead5d1da`。用正式场景整合核对教学至同槽完成档的四区九房、连接、三门户、真实任务与恢复。增补整线原始采样、B05 逐轮回执、两容量完成档的独立进程读回、感染及实际修复舱、回滚和全程原生绘制采样。提供独立空槽及合法 CP-03 试玩入口。整合过程沿用 R01 生产规则，用户实玩与本批独立复审待完成。[P4-H 工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/README.md)

## 2026-12-08 · P5 Wave 1 · PURGE 软件、数字界面与剧情

P5 启动盘点确认 D01 为 PURGE，并补记 P4 用户接受新版 B05、直接检查点和完整主线。用户免除 G-R01、G-Final、H 三个末尾提交的额外独立复审。正式入口挂载原创复古软件桌面，按真实档案提供新开、继续、报告和异常恢复入口。独立配置保存 Master、Music、SFX 与显示。正式 HUD 读取生命、能量、任务和 Boss，检查点仍按 DEC-128。五幕接入正式事件，终局报告区分胜利与完成档，提供仅重写持久化。加入统一 Windows 试玩入口与独立记录。P5-D/E/F 接口及现有音源资料随批归档。[裁决](DECISIONS.md#dec-129) · [试玩与工程证据](evidence/p5-wave1/README.md)

## 2026-12-08 · P5 Wave 1 最终归档

用户实玩接受 PURGE、HUD、五幕及报告。修复关闭取消时沿用旧失败状态的问题。DEC-130 确认三首对应 8-bit 改编，逐曲许可保留 D09。P5-D/E/F 已获连续授权。[最终归档](evidence/p5-wave1/FINAL.md)

## 2026-12-08 · P5 Wave 2 正式视听

正式入口接入事件驱动的战场效果与死亡解体，复用 P4 传输，最终净化图衔接真实报告。新增 SA-01～12、四区 AMB 和 36 件原创 PCM。DEC-130 的三轨逻辑已接入，正式曲目因逐曲许可缺口静默。工程回归完成，用户集中试玩和独立复审待完成。[工程与证据](evidence/p5-wave2/README.md) · [资源登记](evidence/p5-wave2/RESOURCES.md)

## 2026-12-08 · P5-E 本机音效替换试听

用户确认替换本机候选中所有有对应事件的声音，现有映射共 14 项。用独立试听入口接入外部 WAV，默认播放候选音效，游戏内按 F7 可回切现用音效。分开部署、门禁、解保、CLEANER 死亡及守护失败的触发。工程基线为 648999648230ab0cbb2a21a07f0d7eca5a1c9c60。试听工具和原始素材留本机，正式采用等待实际试听、来源及用途许可。

## 2026-12-08 · P5-F 本机课程试玩接入

按用户提供的 MONACA 课程用途回复及其确认的全部 BGM 范围，在既有独立音效试玩入口启用本机三首 8-bit 候选。按 DEC-130 复用 Music 播放器与分区映射。外部文件 SHA-256、使用说明和配置留在本机。此时再分发与录音权属仍由 D09 跟踪，结项裁决见 DEC-135。

## 2026-12-13 · P5 本机试玩反馈调整

根据用户与初见试玩反馈，在独立试玩入口把两次切歌提前到接管提示出现和进入 Boss 房。B 组提高有效命中、撞墙及普通敌人死亡音量。在机体旁用随动折线显示单条短提示，首次文件净化按范围、能量和冷却触发。取消自动入房任务、出口和支线指路，保留暂停查询、战斗数据与存档反馈。变更范围、实机画面和验收点见本机试玩目录 `REVIEW-2026-12-13.md`。此时仅为本机试验，正式采纳见下项。

## 2026-12-13 · P5-A～G 正式结项

基于 Wave 2 固定复审，先在隔离副本复现存档目录短暂消失时重试入口丢失，再以 `c7f7384a608f50f05f891935ef8763a3f6a09ab5` 修复 P5-W2-01。仅同次失败保留重新读取资格。存储协议、成功条件与旧档保护不变。

`0c26585140ef94029a69a4b417ef97d7641d390b` 将接管与进房切歌、内置音效增益、随动折线和精简提示纳入正式工程。传输交互与提示共用资格判定。库外本机入口复用正式 UI 和单轨播放器，外部素材保留在本机。

用户以此前实际试玩与本机优化确认 P5-G 合并验收完成，沿用波次独立复审。同步 [DEC-131～135](DECISIONS.md#dec-131)、设计、架构、路线和[阶段证据](evidence/p5/ARCHIVE.md)。按用户裁决关闭 D09、PV-RISK-011 及其余未结风险。未启动 P6。

## 2026-12-13 · P6-A～E 合并测试与候选归档

用户授权从 `8850b6912da536b7b5b6e6a07d806f2f837b8ff2` 合并完成五批，沿用 P0～P5 既有验收。独立克隆发现引擎首次导入会处理历史证据，并生成未跟踪的脚本和着色器 UID。`31f47062e958e4407efa50cdf54c4aa31371e1d6` 补齐 10 个 UID 并排除 docs 目录的引擎扫描，保留历史文件和直接读取路径。

实窗首次 B05 蓄力有长帧。`f6a20da0d93b40d4139e794556b28660841f07f6` 仅调整 BossView 发光材质的准备时机，保留亮度、锁线、预警、弹道、规则和冻结模型。[技术说明](GAME_ARCHITECTURE.md) · [原始计时与复验](evidence/p6/PERFORMANCE.md)

`b8f58bd0eef34d7180e1eb0a827d4488d228cbaf` 增加 [P6 复核工具](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6)，补齐低血、连续战败、放弃擦弹收益、实窗负载、资源和画面检查，修正锁线及单轨观测。`9058a0d6b5e1dbe46eb78d5c4de23d04884875c1` 沿引用补查 P2 跨目录运行资源。

`0cfe54b645faafa2efbcd09c126f6e40e5324c3a` 增加 CP-01、低血 CP-02 和守护重打的分段测量，区分读档恢复、战斗、波次间隔与清场后等待。

按 [DEC-136](DECISIONS.md#dec-136) 使用默认实测作阶段依据，保留用户接受的限帧未达标记录。同步 GDD、路线、日志、[验收总表](evidence/p6/ARCHIVE.md)及复核材料。未改设计和许可范围，未重开历史风险，未启动 P7。候选待固定提交独立复审。

## 2026-12-13 · P6 候选体验评估与文档校对

按用户授权评估现版地图、表现及流程。[评估与复现记录](evidence/p6/PLAY_REVIEW.md)列出 R3 跨区粒子问题和 CP-03 两种记录顺序的实测结果。按 DEC-124、125、127、128、129 校正[关卡](LEVEL_DESIGN.md)、[美术](ART_DIRECTION.md)和[创意池](IDEA_POOL.md)中仍沿用旧版的支线位置、守护、传输、检查点与 B05 描述，保留历史试制记录。IDEA-032～035 仅为候选，未改 GDD、正式决策、运行文件或阶段状态。P6 固定提交仍待独立复审。

## 2026-12-14 · P6 体验打磨，IDEA-034 四区动态环境

按 [DEC-137](DECISIONS.md#dec-137) 以用户指定的已验收工程为底本。制作原创扫描盘、文件叠、并行阵列、断环、四区铭牌与配套动画。正式场景替换原场外长块和下层底色。监听既有时钟、感染格、守护任务、阶段与胜利演出。打包为 11 个网格，调整曲线分段、碎块密度、铭牌位置和支线桥下布线。保留战斗规则、地图、镜头和音源许可边界。

首次画面对照后依用户补充要求，改用七处房间直载迭代。最终集成分开录制、回归和计时。沿用原独立试玩入口。[对照、演示与测试](evidence/p6-env/README.md)交用户集中验收，另待固定提交独立复审。P7 未启动。

## 2026-12-14 · P6-P 验收补记与 P7-A～C 候选归档

用户确认 P0～P6 完成。以 [de5643cb4028788979093374baaf5c4e7cab9991](https://github.com/FreeGiv1ng/NieR-Panda/commit/de5643cb4028788979093374baaf5c4e7cab9991) 补记 IDEA-034 用户实际验收与 ChatGPT 增量源码、证据复核通过，无新增阻塞或必改。按 [DEC-138～139](DECISIONS.md#dec-138) 改为个人独立游戏。取消课程及专项展示材料，不设 P8。

- A　沿用 PURGE 徽标，加入版本、Windows x64 Release 预设、显式运行清单、配套声明、ZIP 与隔离测试工具。干净克隆发现 Plex 许可行尾差异，按 Git 的 LF 核对。制包提交 [19bb26b4e4b4cdfeb8a4e3c8437ca1528ae48d2f](https://github.com/FreeGiv1ng/NieR-Panda/commit/19bb26b4e4b4cdfeb8a4e3c8437ca1528ae48d2f)。没有修改玩法和正式美术。未扩大音频许可或增加整体开源许可证。
- B　编写[玩家与开发说明](../README.md)、[项目技术报告](PROJECT_REPORT.md)及[发布准备单](evidence/p7/RELEASE.md)，同步路线、设计及交付口径。
- C　[候选证据](evidence/p7/README.md)归档构建、恢复、两条主线和公开负载实测。候选包和 SHA-256 留在本机。用户最终发行验收和 ChatGPT 合并独立复审待办，正式标签、Release 及结项尚未执行。

## 2026-12-14 · v1.0.0 正式发行与项目结项

按用户最终授权和 [DEC-140](DECISIONS.md#dec-140) 补记两项验收。核对正式 main、候选提交、发布前标签状态、许可清单及原包后，创建并推送指向 `1fdddf9779f1d64139f3657700a48d6d9ec084e4` 的附注标签 `v1.0.0`。通过 GitHub CLI 创建草稿，仅上传原 ZIP 与 SHA256SUMS.txt。核对草稿后正式[发布](https://github.com/FreeGiv1ng/NieR-Panda/releases/tag/v1.0.0)，回读标签、Release 及附件均一致。

[项目报告](PROJECT_REPORT.md)、[README](../README.md)、[路线图](ROADMAP.md)、设计与证据页同步结项状态。[发布记录](evidence/p7/RELEASE.md)保留制包提交、验收提交和附件散列。结项提交仅更新文档，未改运行内容或发布标签。P0～P7 全部完成，不开设后续阶段。

## 2026-12-15 · 结项后维护

按用户授权清理本机历史日志、缓存、测试副本和交接材料。部分未公开的过程材料已移除，复核各轮结果请以固定提交和仓库留证为准。正式包、发布回读副本、独立原型及制作源保留。

新增[验收与复审索引](evidence/README.md)，串联历史试玩、失败试跑、用户验收与独立复审。更正主场景说明，区分早期存档路径、交付计划和发行结果，将私人会话引用改为公开归档，移除已有资料目录中的空占位文件。未变更游戏、验收结论、发行包或标签。

## 2026-12-15 · 精简正式分支

按用户决定，从当前分支移除 P2～P4 全部历史证据目录、旧单房场景、两个试玩菜单和历史测试工具，清除仅匹配已移除路径的 Git 属性。原文中的相关链接改指[清理前提交](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。保留正式运行所需的地面、门、脉冲着色器和供能脚本，以及音效生成、环境烘焙和 Windows 打包工具。

本机同步清理剩余的历史开发副本、试听实验、独立试档、测试环境及模板缓存。原验收结论沿用。复现正式包需自行安装 Godot 4.7.2 对应导出模板。
