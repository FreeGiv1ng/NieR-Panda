# 正式场景、会话与玩家控制

## v1.0.0 运行入口

从 [campaign.tscn](../scenes/game/campaign.tscn) 进入 PURGE。[Campaign](../scenes/game/campaign.gd) 读取 `user://purge_settings.cfg` 和 `user://campaign/checkpoint`，开始或继续游戏后才创建战场。源码与发行版可能共用此槽，复测请使用隔离环境。

下文按接入批次保留实现及交接条件。`main.tscn` 是已移除的 P3 单房入口，按需查阅[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。查最终流程见[项目报告](PROJECT_REPORT.md)，查运行资源、排除项和复测步骤见 [P7 记录](evidence/p7/README.md)。[阶段验收索引](evidence/README.md)列出了各项回归和后续裁决。

## P5 最终集成 · 2026-12-13

- `CampaignUI` 只对正式入口挂载 `PlayerCallout`。按相机投影跟随 CLEANER，首次操作按每种动作独立计时。移动读机体方向，射击和闪避读能量账户的成功回执，净化以 R1 的实际文件进度判断。E 提示与执行共用 `can_checkpoint()`、`can_transfer()`。模态窗、传输、换房和清理时收起。任务详情仍可从暂停主动查询。
- 重建失败窗时，`_retry_generation` 只记住此前展示过重试入口的代次。仅同代 `empty` 沿用该入口，恢复仍由原控制器重新读盘、校验、重建。未改 `CheckpointStore.read_slot()`、事务或存档格式。[P5-W2-01 回归](evidence/p5/ARCHIVE.md#retry)
- `CampaignMusic` 从 UI 取得接管页面状态，避免跳教学初始化时提前切歌。进入 B 或退回 ACCESS 时由当代 `frame_entered` 立即选曲。逐帧按真实状态复核，曲目相同则保持原实例，终止时解除监听。公开清单为空。本机试听只为同一播放器装入已登记来源。
- `CampaignAudio` 在原有调度器调整 `hit`、`wall`、`fragment` 的增益，`PANDA CORE` 只触发独立终局反馈。音频只消费事件。[混音与资源](evidence/p5/ARCHIVE.md#sound)

## P5 Wave 1 软件、会话和表现接口

项目运行入口仍为 `scenes/game/campaign.tscn`。正式入口先挂载 PURGE，菜单状态直接读取单槽存储。只有开始或继续操作才建立游戏会话。返回查杀中心调用 `CampaignFlow.leave_campaign()` 释放当前战场，重新读取存档并恢复普通指针。既有独立回放入口可继续注入自己的 `slot_directory`。本批 Windows 试玩入口设置独立的查杀槽和设置路径，活动会话使用同一正式场景。

| 接入 | P5 Wave 1 接口 |
| --- | --- |
| P5-D 三维表现 | 从 `GameSession.lifecycle` 获取会话代次及清理事件。死亡消费 `combat.resolved` 的 `death`，节点失败消费 `mission_terminal` 的独立原因。传输使用 `RunRecovery.resolved` 的 `transfer_departure`、`transfer_arrival`、`control_restored`。终局演出依次读取 `victory_locked`、`final_root_released` 和 `completion_recorded`。报告回调可在纯演出结束后触发。 |
| P5-E 音效与环境 | `PurgeSettings` 建立 `Master`、`Music`、`SFX` 总线并持久化独立音量。各玩家、敌人和功能事件继续从 `combat.resolved`、`resources.recorded` 和 `RunRecovery.resolved` 取值。批次内保留 UI 层单条反馈机制。 |
| P5-F 单轨音乐 | 按软件、区域及终局状态切换，播放器送 `Music` 总线。使用已校验的本地或内置资源及静默回退，许可与曲目次序按设计专册。 |

软件层、数字世界窗口和 Vitals 共读同一状态。生命、容量、能量、任务、Boss 与存储结算仍归既有正式系统。UI 回执随帧切换或清理事件失效，战场重建时重新订阅新的 combat 和 resources。终局重写仅调用 `retry_completion()`，原胜利和净化事件不重发。[试玩与验证](evidence/p5-wave1/README.md) · [资源及后续许可证据](evidence/p5-wave1/RESOURCES.md)

正式退出确认记录当前会话代次和窗口上下文。取消以当前 `failure_reason()` 为准，活跃无模态会话解除确认带来的暂停；真实失败保持失败窗。成功替换清理旧会话和焦点，失败重试保持原房间、存档和反馈。[修订前后原生回归](evidence/p5-wave1/FINAL.md)

## P5 Wave 2 表现、音效和音乐

正式入口挂载 `BattleEffects`、`FinalPurge`、`CampaignAudio`、`CampaignMusic`。旧专项继续通过其独立入口运行。战场特效在已注册会话上读取 combat、部署和恢复事件，跨连续房卡释放临时表现，跨代次销毁旧节点并绑定新的战斗与能量事件。传输使用既有抽离和重组视图，门禁使用真实开门回执加音效。普通弹借实际发射批和实际抵消结算触发声音，Boss 三香按实际时序聚合。

`RunRecovery.accept_victory()` 继续负责锁定胜利、停威胁、释放根与生成持久化负载。`FinalPurge` 只接收本代次的 `final_root_released`，报告在纯表现完成后显示。Esc 或关闭窗口请求可完成纯演出并进入相同报告；报告的失败写入只调用 `retry_completion()`。终局显示计数与存档代次分开验证。

`CampaignAudio` 的战斗声按优先级在八个同时发声席位内选用二维或空间播放器，环境音独立。暂停时世界声立即清理。音乐使用单个 `AudioStreamPlayer`，按软件、教学校验、正式战斗和胜利状态路由，不参与游戏时间轴。原作品许可缺口与实际加载结果按轨登记。[实现和回归](evidence/p5-wave2/README.md)

Godot 4.7.2 的 F5 进入正式流程。首次游戏从 T1 (0,0,4) 出发，WASD 移动，鼠标即时瞄准，−Z 为推进方向。P4-D 从 R3 北门连到休整区，经 P-02 实际重建 PROCESS 扇区，R4 清场后开放 H-03 及 R5 接入口。P3 的 R1 单房入口仅在历史版本中提供。[正式入口](../scenes/game/campaign.tscn) · [P4-D 工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/README.md) · [P3-A 架构验收](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/README.md) · [P3-B 实现与复现](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md)

正式 R3 在准备期携带世界格集合，允许折返，传播截止为无穷。跨过激活线后部署四个稳定身份，锁门并从开战时刻安排首次传播。HUD 读取现有 InfectionWorld 的五区比例；RoomMission 统一判断存活、必要名单与当前比例。F5 在失败物理步开放已有重试界面，使同一次死亡在不同绘制率下均可于同一物理步确认。M→L 机位独立平移与改变镜距，按区域坐标跨帧保留滤波队列。本卡门边满速与连闪的入场延迟已获用户接受。[正式时序与回归](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-c/README.md) · [接受范围](DECISIONS.md#dec-122)

## P4-B 区域与会话

P4-D 复用 RunRecovery 的候选发布与单槽代次。CP-02 成功提交后或明确跳过后，P-02 接收 E 输入，抽离与重组各 0.45 逻辑秒。恢复 CP-02 时按快照重建休整区、R2/R3 已封入口与 P-02 资格。F5 按当前批次控制 F / 容量内容的显示、净化与领取；历史试件保留原配置与存档格式。复制配置可为本源的实际子代覆盖 HP，统一部署器仍在实际激活后登记必要身份并消费预算。[正式编排](../scripts/levels/p4_b_flow.gd) · [部署](../scripts/enemies/deployment.gd) · [事务与读回](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-d/storage/README.md)

| 部件 | 正式运行职责 |
| --- | --- |
| Campaign 与 CampaignUI | 接入正式生命能量 HUD、准备及任务提示、系统异常剧情、CP-01 确认及传输。采用独立的正式槽位 `user://campaign/checkpoint`，复用 P3 的单槽协议、独立教学标记与确认窗口。 |
| P4-B 房卡与 GameSession | 越过准备区内缘后，用房卡覆盖值调用现有部署系统，建立并封闭实际必要名单。战斗和成功判定仍由 CombatWorld、RoomMission 与 InfectionWorld 结算。 |
| 同区连续移动 | 单个区域一次建立全部地板、门、独立墙块和功能实体。墙格合并出的物理盒同时供 CLEANER 和弹丸使用。步行越过门槛时，按各房中心差平移局部坐标；保留同一 CLEANER、能量账户、物理时钟、操作与飞行中的弹丸。固定房内机位经走廊平滑衔接。回返窗口及成功门禁来自实际房间状态。 |
| 跨区与恢复 | CP-01 成功后接近 P-01 并按 E，依次抽离、实际载入 DATA、重组、恢复控制。检查点恢复从有效快照重建会话，将未保存的感染、领取、战斗和门禁状态回滚，清理旧代输入、账户与对象。 |

R01 将镜头焦点与镜距保存在扇区坐标中。关闭出口时维持本房构图，打开出口后按通道进度取目标。DEC-121 确认焦点平移上限为 27 格/秒、镜距深度参数上限为 4.5 单位/秒，取最近 12 个限速姿态的均值。固定战斗机位沿用 DEC-108 的 68° 和 34.5° FOV。[四房适用边界](DECISIONS.md#dec-121) 局部原点切换只换算当前相机位置，不推进滤波时间。相机姿态变化后，CLEANER 用当前鼠标位置重新投影。进入 STORY 对话时会话时钟暂停，镜头可在物理步内继续收稳。[参数、实测与边界](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b-r01/README.md)

[区域编排](../scripts/levels/p4_b_flow.gd) · [空间及相机](../scripts/levels/p4_b_space.gd) · [房卡配置](../scripts/levels/p4_b_cards.gd) · [本批实测](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-b/README.md)

## P3 基础场景的创建、所有权与退出

| 入口 | 职责 |
| --- | --- |
| `main.tscn`、`scenes/game/main.gd` | Main 配置当前窗口，加载默认 Resource，将创建请求交给子节点 Session。配置无效时记录错误并以非零码退出。 |
| `scripts/core/game_session.gd` | 一个实例拥有一份运行配置副本、初始种子、一间房和自己的逻辑时钟。接受初始化后才发布就绪事件。 |
| `data/world/default_room.tres`、`scripts/world/room_spec.gd` | 默认选择 R1。以房卡名查净尺寸、连接端及参考起点，未知房卡无法启动。多会话可共读原始 Resource。 |
| `scripts/world/world_room.gd`、`scenes/world/world_room.tscn` | 把经过校验的空间参数赋给新场景实例，组合同源环境与 CLEANER。每个实例独立生成场景节点。 |
| `scripts/world/room_shell.gd`、`scenes/world/room_shell.tscn` | 构建地板、单位墙环、实际连接端的三格门槛和外围底座，持有固定机位、灯光和环境。 |
| `tools/p3_a/` | 以独立进程或 `--script` 运行受检入口、逻辑测试、窗口与采样工具。 |

`start(spec, seed)` 只接受已入树、尚未启动的会话及有效房卡。调用者后续变更 Resource 不会写入本次会话。种子是起始状态的一部分，本批没有随机玩法。房间通过 `add_child` 归属 Session。清理按停止物理处理、发出清理通知、释放房间与配置、归零时钟的顺序进行。重复 `stop()` 安全。离树时同样执行清理。同步通知期间的嵌套启动、停止或重置受到保护。

`reset_for_test()` 只用于测试已启动的会话。它以同一配置副本和种子新建房间、增加代次，允许核对旧节点的弱引用已失效。正式恢复由 RunRecovery 校验单槽后调用 `replace_room()`。

## 事件和时间

观察者连接会话的类型化 `lifecycle(kind, session_id, generation, sequence, physics_step, logic_seconds)` 信号。身份取自发出信号的实例，代次区分该实例的各次运行。每代先收到 `room_ready` 和 `session_ready`，重置过程在旧代发出 `cleanup_started`，新代恢复后发出 `reset_completed`。同一代内的序号可重建发布顺序。显示层只读标量与已建立状态。订阅跨本实例的重置生效，释放实例结束订阅。

每次有效 `_physics_process(delta)` 推进一步并累计逻辑秒数。最近物理步保留起始秒数及有效时长，死亡当步以致死接触时刻收束。`last_step_time(offset_seconds)` 把有效步内偏移映射到逻辑时刻，步首和步末都可取，无效输入返回 NaN。同一步的两个不同偏移可能代表先后两个事件。相同偏移可代表同刻，稳定序号供观察者回放。性能工具另用单调墙钟统计帧间隔。当前测试参考为 60 Hz。

## 空间、显示和资产

房间局部格心原点位于中央地面，XZ 为战斗平面，+Y 向上，+X 向右，+Z 为入口与相机侧，−Z 为推进方向。一格等于一世界单位。格心使用整数，净边界落在半整数，每侧只在实际步行连接处设置三格门洞。后续感染使用整格，移动和弹道使用连续坐标。

| 房型 | 净场 | 使用房卡 | 相机位置倍率 |
| --- | --- | --- | --- |
| S | 15×13 | T1、T2 | 17/21 |
| M | 21×17 | R1、R2、R4、R5 | 1 |
| L | 25×21 | R3、R6 | 25/21 |
| XL | 29×25 | B | 29/21 |

DEC-105/108 的 M 机位为 (0, 33.378619, 15.385837)，各房位置乘以（净深＋4）/21，共用 +Z 侧 68° 俯角、34.5° 垂直 FOV。正式 Main 在入树时为自身窗口设定 1920×1080 参考视口、保持宽高比的 viewport 缩放和 4× MSAA。项目使用 Forward+，可独立启动原 P2 查看器。房卡起点沿用关卡参考位置，正式碰撞半径和接触时序仍待对应批次实测。[相机决策](DECISIONS.md) · [资产继承记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-a/ASSETS.md)

## 后续接入

| 批次 | 读取或扩展的边界 | 对应验收 |
| --- | --- | --- |
| P3-B | 房间局部坐标、CLEANER 地面根点和标记、实际相机与内容矩形 | 输入、转向、贴墙滑动、合法站位及窗口焦点。PV-RISK-007/008/009。 |
| P3-C | 连续空间、物理步与实际步内时刻 | 连续碰撞、Y/N 与盾部位、伤害及同刻。D03 已裁决，PV-RISK-010/018 延续。 |
| P3-D | B/C 的实际移动、接触与伤害结果 | 能量、擦弹、闪避、净化及真实收益。PV-RISK-005。 |
| P3-E | 局部格心、会话内房间身份及经确认的能力结果 | 感染、递归、任务指标与功能实体。D04 已按 DEC-117 裁决，D05 待 P4-E。PV-RISK-012/019 继续跟踪。 |
| P3-F | E 的任务状态、配置和房间身份 | 快照、单槽事务、失败恢复及最后有效快照。PV-RISK-012/013。 |
| P3-G、P6-C | 前序正式系统、真实流程和 D02 性能记录 | 综合回归、用户手感、完整游戏帧时间与长期回收。PV-RISK-011 已按 DEC-135 关闭，P6-C 指标保留。 |

P3-A 至 P3-E 的固定工程基线均获独立复审通过。用户完成了 P3-C 主体五项、P3-D 六项及 P3-E 六项试玩。D03、PF-006 与 D04 已裁决。[P3-D 补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-e/prior.md) · [P3-E 补记](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-f/prior.md)

## 玩家、输入与查询

房间拥有唯一的 `Cleaner`（`CharacterBody3D`）。其地面根点给出真实位置，XZ 输入与 Y 轴锁约束移动平面。独立球形 `MovementShape` 仅接触墙体层，中心距地 0.5 格，半径初值 0.43 格，可调。子节点 `Model` 完整实例化 P2-C 包装，原包装的 Center、Forward、Muzzle 保持局部坐标和 −Z 前向。受伤、擦弹及 Boss 半径留给各自批次。

每个物理步将 WASD 合成为归一化方向，以当前步长向目标速度收敛。有输入按 48 格/s²，无输入按 56 格/s²，速度上限 7.5 格/s。每步至多四次以原生球体 move_and_collide 扫掠取得接触点与法向。额外 0.02 格仅用于探测，推进量封顶于本步请求；按球半径及 0.001 格安全间隙计算触面比例，再沿切线解算剩余行程。步末以地面根点的实际位移除以步长取得实速。持续顶墙时移除指向接触面内部的速度分量，使反向输入可从已阻挡的状态起步。RoomShell 按原墙格的视觉网格边界合并连续同类墙段，生成两组静态阻挡。门段位置来自九房实际连接；历史查看器单独使用纯视觉墙环。

| P3-C/D 可读值 | 坐标、时机与用途 |
| --- | --- |
| `global_position`、`motion_velocity` | 玩家地面根点及最近一次真实物理位移的速度，单位为格、格/s。 |
| `move_direction` | 最近物理步的世界 XZ 输入方向。无输入为零，顶墙时仍可与实际速度区分。 |
| `aim_point`、`aim_direction` | 最近有效 Y=0 交点及即时单位方向。合法指针事件和移动后的物理步都会更新。模型独立以 12 rad/s 跟随。读取方向可绕开表现插值。 |
| `pointer_position`、`pointer_valid`、`primary_held` | 指针采用 1920×1080 逻辑像素。有效左键按下且持续符合投影条件时提供持有资格，失效时取消，重新按下可再取得。P3-C 可结合自身射击时序及支付条件使用。 |

Windows 客户区像素由 Godot 窗口变换映射到逻辑视口。正式玩家取得已映射的鼠标事件坐标，直接用当前 Camera3D 穿过该像素的射线与 Y=0 求交。窗口之外、留边、无有效前向交点及与玩家重合的目标均保留最近有效方向。准星按 P2-B 的断开十字绘制。失焦清除物理按键、速度与左键资格，释放房间同时释放玩家。测试可按物理步提供方向、逻辑指针与按下状态，复用同一投影、运动及资格判定。[原生窗口实测与轨迹](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-b/README.md)

## 弹丸、支付与战斗结算

每代 GameSession 在已生成的房间下创建一个 CombatWorld，读取 WallBarrier 与 GateBarrier 的真实箱段。会话在一次物理回调内依次采样射击、推进玩家运动、提交整步战斗，再公布有效时钟。玩家运动由会话显式调用，避免物理节点处理顺序影响命中。死亡立即停止后续模拟，将地面根点和时钟截到致死时刻。重置同步清理旧世界、输入、许可、弹丸与冷却。[会话代码](../scripts/core/game_session.gd) · [支付与死亡实测](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/session)

| 会话与战斗接口 | 当前含义 |
| --- | --- |
| `spawn_paid_player`、`session.resources` | 正式 F5 每代持有真实共享能量。合法持有和间隔就绪后，验证枪口与方向、支付 4、创建一枚白弹，成功才启动间隔。P3-C 试件可另加 `shot_permit` 拒绝条件，批准时仍需支付。 |
| `player.motion_path` | 每项的 `t0/t1` 是本步的归一化时间，`from/to` 是真实地面坐标。含贴墙前后的各段及剩余静止段。伤害查询逐段对敌弹和本体求相对运动。 |
| `session.combat`、`resolved(event)` | 同代内弹号稳定，跨重置使用会话实例、generation 与弹号区分。事件携带逻辑秒数与对象身份。出生、接触、免伤、消弹、净化、擦弹和退出均可观察。结算直接读取同刻组与实体状态，信号到达次序只用于显示和取证。 |
| `hp/failed/failed_at/protected_until` | 整数生命、失败锁及其时刻、全局保护的结束时刻。独立免伤区间与全局保护取并集，持续危险接触在首个重新有效的时刻可结算。 |

逻辑枪口用原包装 Muzzle 的局部偏移随即时瞄准方向旋转。其原锚点高 0.12，弹心置于 P2-C 既有高 0.58 的平面，两者的 XZ 坐标在模型转向完成时一致。白弹 45° 横截面的 XZ 包络为 0.22×0.52，Y/N 取主体半径 0.4425，光晕和短尾属于表现。参考速度为 16/5 格每秒，寿命为 1.6/4.8 秒。0.16 秒最小间隔按物理采样机会发射，60 Hz 持续按住且能量足够时相邻成功发射间隔为 10 步。射速、寿命与 5 HP 取自冻结原型，弹径取 DEC-109。[集中参数](../scripts/combat/tuning.gd) · [能力试玩](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p3_d/lab.tscn)

CombatWorld 对每个实际时间段收集候选，按绝对秒数排序，使用锚定该组最早事件的时间容差。有效的一对一抵消先处理，对真正同刻仍有效的危险取最高伤害。部位命中与保护解除按 DEC-073、055、064 各自的条件处理。N04-S 使用黑体与白锥的真实闭合网格、完整层级变换及白弹有限高度。正式入口按首次连续接触决定拦截或承伤，出生时即检查真实重叠，黑白同刻由白锥拦截。历史候选可在独立实验中重放。[结算代码](../scripts/combat/combat_world.gd) · [专项证据](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c-final)

时间容差为 10⁻⁷ 秒。物理步右端点容差带内的候选保留至下一次采样，以便边界时刻的新生弹加入同组。相邻扫掠重复报告的接触按身份合并，步内较早的独立接触仍在本步结算。会话关闭时结清端点。危险接触在自身到达及保护截止时核实资格；事件记录实际弹心、接触代表点和时间。转动部位另记刚体根相对速度、角速度和各见证点相对速度。调度、闭区间几何与显示层都可在原始轨迹中复核。[跨步同刻、致死与免伤修订](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-c/combat/README.md)

## 共享能量与主动能力

GameSession 为每代创建一个 SharedEnergy。容量 100，基础射击、闪避与脉冲的单次费用分别为 4、20、30。正式同时请求按闪避、净化、射击尝试，每个请求独立核验余额、方向、执行期和自身冷却。空格和右键按下沿只消耗一次，左键按住可在下一个合法物理采样点再申请。一次合法发射产生一个真实弹号。会话结束时旧资源关闭，旧引用失去支付或入账资格。[资源实现](../scripts/combat/shared_energy.gd) · [会话](../scripts/core/game_session.gd)

能量记录包含会话实例、代次、递增流水号、逻辑时刻、实际变动、名义金额、溢出、结果及原因。自然恢复积分到已结算时间前沿，战斗 8/s，松开有效射击或成功消费后经过 0.8 秒转为 22/s，跨越阈值时分段积分。持续合法持有即使缺能也保持 8/s。先前区间的入账可用于新请求，尚待合组的同刻擦弹收益在消弹、伤害和退出完成后入账，每弹最多 5；满能溢出即时丢弃。只订阅 `resources.recorded` 可留存完整台账，正式会话常驻存储不随日志长度增长。[联合回放](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d/session)

闪避使用锁定的输入方向或合法瞄准。每次用 20 格/s 连续扫掠 0.18 秒，并单独裁切末步。DEC-116 确认末速采用 A 清零，同一步的剩余时间恢复普通运动。危险区只在受伤保护与闪避免伤并集以外造成伤害。另两种末速仍可在历史 F6 试件对照。模型抽离与重组沿实际折线，位置和无敌由逻辑时钟决定。[三种曲线](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d/dash)

净化成功时以玩家地面位置入同刻队列，清除与半径 4.5 圆接触的 Y，输出 `pulse` 的 `center/radius/cleared_ids` 及各枚 `exit.reason=pulse`。擦弹按逐弹相对运动计算内外转换。全程处于免伤的经过、实际命中、触及无敌受伤区或未离开即退出均拒奖。单次经过仅部分处于免伤且远离危险区仍可获奖。DEC-116 确认出生在外圈内从出生时起算，相切后证实离开可获奖，真正同组销毁优先于完成。[连续几何与资源明细](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-d/contacts)

## 感染、任务与守护

GameSession 为当前房间创建 RoomMission，持有独立于场景节点的 InfectionWorld。默认新游戏建立初始模板，`start(spec, seed, world_state)` 可以带入既有世界。显式测试重置从新世界开始。区域以房间及对象组成的 ID 定位，连接有扇区与局部原点。格心、锚点及功能模型共享配置。图在安装前检查稳定身份和有向无环约束。成功净化按同扇区的相对位置找直接目标，迭代遍历依赖并去重，允许通过已净化中间节点。R3.S 另有三个直接再感染目标。位置、原始模板、仍感染的格集合、终态和一次性消耗标志分别保存。[配置](../scripts/world/infection_config.gd) · [状态与内存导出](../scripts/world/infection_world.gd)

CombatWorld 收集真实步内运动线段上的伤害格闭区间、供能矩形出入口、弹与节点首次接触、源传播时刻及守护截止，与现有候选共用 10⁻⁷ 秒分组。同次已付款脉冲复用原弹号集合，并按格心和锚点更新世界。D04 决定本组内净化与传播的先后，所有有效伤害仍走统一保护与最高伤害规则。随后 RoomMission 读取完整已提交状态，锁定当时的成功或失败，撤销供能，退出残弹，停止后续敌弹生成、传播和危险地面。玩家生命归零与守护完整度归零分别记录。成功后仍可移动、回能、净化。[战斗](../scripts/combat/combat_world.gd) · [任务](../scripts/combat/room_mission.gd)

普通运动在每段起点采样地面，包括闪避结束后的普通尾段。冻结原型的惯性倍率 0.45 对应 21.6 格/s² 加速、25.2 格/s² 减速，最大移速 7.5。净化付款当步，释放点附近所有可覆盖样点的格心已确定进入脉冲，普通运动立即用正常响应。伤害区按整条实际路径连续求交，受保护时可推迟至保护期末。R5 的 12×6 闭矩形逐段计算有效停留时间，经 `resources.set_supply` 积分及撤销。R5 上方时钟、就地六段完整度及四个供能触点均读实际状态。R3 上方条读取五区当前完整净化数。无图形订阅者时同样可完成所有任务结算。[会话](../scripts/core/game_session.gd) · [表现](../scripts/world/infection_view.gd)

后续部署者用真实目标表调用 `mission.enroll`，用 `seal_roster()` 标记必要初始名单已提供。之后实际生成的子代可继续登记。正式 F5 R1 目前仅有玩家和文件，必要敌人名单留到部署时封口，避免空场自动通过。P3-F 可在已结清的边界分别读写 `grid.snapshot()/restore()` 及 `mission.export_state()/restore_state()`，重建必要目标须提供匹配的真实身份，供能重按所在位置判断。P3-F 已接入 H/F 领取、写档与恢复事务，部署接口见下节。[接口专项](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-e/timeline/contacts_final.log) · [实际操作入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p3_e/lab.tscn)

## 生命、检查点与恢复

当前房间的 CombatWorld 持有整数 `hp/max_hp`。HUD 读同一对象，按实际容量居中绘制五格或六格。H-01/02/03 及独立晶体从 InfectionConfig 取得稳定身份与逻辑中心。CombatWorld 对 CLEANER 每段真实位移与半径 1.1 的闭圆求交，同刻伤害结清后才发 `function_claimed`。满血不消耗 H，F 净化只解锁，接近晶体时当前与上限同时加一。已领取身份存入 InfectionWorld.spent，重新加载表现可直接读出。[普通及高速领取检查](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-f/rewards)

RunRecovery 在安全区域管理 STORY、REST、LINK-05 和 ACCESS 四个节点的进入资格、E 键预览及可选跳过。确认窗口暂停整个会话时钟并清理运动和动作输入。确认先生成候选世界和修复值，在同目录完成候选写入、关闭、读回、语义校验和发布，然后才更新本代生命、能量、节点和门禁。可选跳过只改本局节点。普通换房携带真实生命、余额、脉冲剩余冷却与回能等待。门禁由实际前房终态和有效检查点／跳过决定。[恢复控制器](../scripts/recovery/run_recovery.gd)

单槽采用版本化 Godot Variant 字节，文件头与 SHA-256 校验覆盖载荷，禁用对象反序列化。磁盘字段仅含配置身份、代号、恢复点、生命和能量、任务终态、感染格和锚点、节点与剧情状态。读取时核对字段类型、稳定身份、可达的检查点顺序与已完成房间，准备合法场景后才替换旧会话。控制器的 `retry()` 共用于主动重试、死亡、节点失败与重新启动后的继续。教学在独立标记中记录，新游戏清除本局 F 和正式进度。胜利接口须有本代判定者、B 房和实际 CP-BOSS，只在成功取得胜利后生成一次完成载荷；同槽写入失败可以单独重试。P4-G 负责真实胜利授权。[存储实现](../scripts/recovery/checkpoint_store.gd) · [格式校验](../scripts/recovery/checkpoint_schema.gd) · [P3-F 测试与复现](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-f)

## P3-G 移交给 P4 的接口

| 接入对象 | 正式调用与所有权 | P4 实际部署责任 |
|---|---|---|
| 八种非 Boss 敌人 | 生成后以稳定键调用 `combat.add_target` 或 `add_parts_target`，不断提交 `next_pose`；攻击用绝对时刻 `spawn_shot`。移动阻挡、接触伤害、受弹部位各自配置。 | 部署实际 AI、预算、安全生成与攻击，避免在渲染帧中推进玩法。 |
| 保护核心与子代 | `targets` 内的实际保护者和被保护者用各自身份关联。必要目标向 `mission.enroll(key,combat.targets)` 登记，初始名单齐备后 `seal_roster()`。 | 区分已出生的必要子代和待发请求，源死亡时撤销后者，D07 按实际遭遇裁决。 |
| 房卡与连接 | RoomSpec 提供房卡尺度、固定相机与起点；RunRecovery.transition 核对房序、前房终态、门禁。试件安全空间的局部坐标可读。 | 部署正式净宽、门槛、走廊侧舱、回返窗口及传输，不将调试换房键接进正式控制。 |
| 跨房状态 | 同一 RunRecovery 移交 grid、生命、余额及必要等待；旧房目标、弹丸和账户退出，新房使用新代次。跨进程只接受当前已提交的世界。 | 同一局的房卡均接这条边界，扩展正式部署时更新快照配置身份与语义验证。 |
| H/F 与检查点 | H/F 读实际运动线段和世界领取资格；CP 使用 `preview/confirm/skip/cancel` 以及磁盘指纹。UI 订阅成功后的事务结果。 | 按 LEVEL_DESIGN 确认三处侧舱、休整区、剧情与战前位置及实际相机，测试未领 F、低血与双跳。 |
| R5 守护 | 每枚真实敌弹分别传 `node_damage_allowed`、`intended_target`；连续命中、供能矩形和三波终态共用 CombatWorld 时序。 | 必要身份与实际部署分别登记；同刻先判失败。D05 实体与拦截按 DEC-124。 |
| PANDA CORE | CoreBody 复用冻结模型，独立建立仅供移动的实体。脉冲遍历感染和敌弹，目标部位与发射挂点独立登记。 | 正式阶段、保护、必要核心和真实胜利权威在 P4-G 接入，并复验后方危险辨识、D06、D07。 |
| 失败与完成 | 死亡、节点毁坏、主动重试、重新启动继续统一读槽。仅本代真实判定者可调用 `accept_victory`；完成记录失败时 `retry_completion` 只重写。 | R5 重开全时限，Boss 从 ACCESS 重打整战；终局不建立阶段快照。 |
| P5 可订阅结果 | `combat.resolved` 提供命中、伤害、死亡、净化、擦弹、节点、任务终态、实际领取；`resources.recorded` 给出支付、收益及溢出；`RunRecovery.resolved` 给出检查点提交、跳过、恢复及终局已记录，均标明代次或由当代发送者订阅。 | 新会话只挂当前订阅；从实际结果驱动 HUD、修复／失败／恢复及演出，视觉与音效不参与胜负或写档。 |

综合 F6 入口按 1～6 分组。G4 接入同一 RunRecovery，G5 使用 XL 和实体 CORE，G6 使用多枚实际旋转部位与受控弹幕。详细验收、当前推荐与待决、实时负载及下一阶段风险见 [G 技术矩阵](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/README.md) 和 [P3 固定版本总表](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3/README.md)。

用户接受 P4-G 从半径 1.50 格接入 CORE。相同 XL 相机下两档都可合法绕行，两档各自后方贴体位置的 CLEANER 全部被遮挡。正式预警、危险辨识与最终半径须在实际攻击中验证。多旋转部位的混合负载在本机限 60 时两次绘制间隔 P95 为 17.511／17.443 ms，P6-C 按 D02 原门槛验收完整负载与长期回收。[两档原帧](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/core) · [Windows 负载](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-g/perf)

### P3-FG-Final 移交条件

在 P4 房卡接入主动检查点时，交互窗口以同一确认事务的成功结果驱动修复、已激活与门禁。发布失败应保留当前生命、能量和节点选择；该处可以再次确认、取消，或在 CP-02／03 明确跳过。诊断记录供核对 Godot 错误、候选与目标状态、前后槽指纹及候选清理。用户提示继续只显示简洁的失败结果。[检查点协议与本批证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/README.md)

让 HUD 与资源审计按会话代次和流水号订阅实际变动。成功激活的检查点能量按身份和已提交档指纹关联到同一次事务；对照配置目标、原余额及实差，增量只计一次。失败、取消、跳过均保持原余额。进入恢复会话时按快照的 100 配置建立该代账户。跨普通房间继续继承实际余额。[P3 收束](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/README.md)

P4 接手上表九组接口。待本次固定提交独立复审后，由用户与 ChatGPT 明确下一批范围、依赖、交付及授权。P4-A 起接真实敌人及安全生成，P4-E 在三批守护战前裁决 D05 并单列守护弹同刻归属，P4-F/H 验正式 H/F 和检查点及未领 F 的 5 HP 路线，P4-G 验阶段、保护、胜利授权及 D06/D07。D02 的完整负载和长期回收留 P6-C。[各批依赖](ROADMAP.md) · [阶段裁决](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p3-final/review.md)

## P4-A 实际接入

房卡可在活跃会话调用 `deploy_enemies(initial, protections, sources, room_budget)`。部署器先核对整批稳定键、合法包络、初始点和保护图，生成与登记实际目标，按配置 enroll 必要对象，然后封闭初始名单。战中由同代部署器接受有限候选点的波次。预告到期时使用当刻玩家位置及其他活目标的连续姿态重新选点。只有激活成功才会登记必要子代或消耗累计预算。[参数与模型](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/PARAMETERS.md) · [部署协议](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/deployment/README.md)

GameSession 是唯一的物理推进入口。每步先取得 CLEANER 实际运动段，再给活敌人提交本步 next_pose。CombatWorld 将最早攻击或生成截止按绝对秒放入已有接触队列，保留步末开放的同刻组。对于当刻必定存活、任务持续的射手，可以先收集其子弹以共同判断抵消；其余请求要等已知命中、死亡与任务结果结算。活体激活后按剩余区间建立受弹与接触轨迹。出生时重叠的玩家弹可终止新射手首轮。净化覆盖同刻实际出生的 Y。真实死亡姿态和终态截断保留，已出生弹丸继续服从原有抵消、命中、到期及任务清场规则。[会话](../scripts/core/game_session.gd) · [连续结算](../scripts/combat/combat_world.gd)

保护继续由目标记录的 protector／protection 及核心实际生命决定。生命、免伤、资源、感染、任务及存档仍使用九项移交接口中的原权威。表现订阅本代战斗结果；部署器退出时清空预约、表现及信号连接，破坏旧代引用。初始登记接口现返回成功标志，拒绝重复键；调用者可查询目标在指定逻辑时刻的姿态。九项契约的本批覆盖及后续责任见[复核入口](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a/README.md)。

P4-A-R01 在同一时间组内先执行传播和净化，再用实际弹号的抵消配对、墙面退出、部位、保护关系及有效免伤区间检查哪些射手能存活。此检查只读。必要敌人名单与净化目标共用 RoomMission 的完成条件。存活者实际发射后，新 Y 的几何接触可以使另一名射手免于致死，再按同一个时间组检查该射手的发射资格。伤害、弹丸退出及任务终态各自只提交一次。

R01 实测出现精确同刻的终态循环。新 Y 若抢走原本击杀追击体的白弹，该追击体便会杀死玩家，玩家的终态又制约发射。R01 以相同弹形和发射配置做只读比较，沿用先结算原接触、再派发的顺序，当时将这个组合的正式顺序留待策划裁决。六组原始对照见 [R01 终态依赖](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-final/boundaries/README.md)。

P4-A-R02 按 DEC-119 将延后发射限于循环关联的射手。同一时间组里，独立射手的 Y 仍可与白弹一对一抵消。若这次抵消救下另一名到期射手，继续检查该射手及其抵消。处理关联关系时须计入同一白弹的实际配对、多枚白弹对同一目标的合计影响，以及击杀普通核心后受护体在此刻是否承伤。循环所涉既有接触结算后，由实际生命与任务状态决定关联射手能否发射。全部伤害、死亡、弹丸退出和资源流水均经既有正式结算产生。[六组正式结果及规则](DECISIONS.md#dec-119) · [R02 实施与复验](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-a-r02/README.md)

### P4-E 守护接入

PROCESS 的 R4、R5 与相邻通道共用区域空间。R5 准备期可以原路返回，入战后才从会话逻辑时间设置 30 秒截止。房卡向同一部署器登记三批有限身份，完整预告占用活体名额，激活前再次查询几何和名额。旧 D05 移动圆柱、节点受伤和同刻归属相互独立。HUD、可见节点段数及实际供能从任务和会话读取。成功后活着的可选敌人退出调度并保留结算 HP；失败重建依据最近有效检查点。LINK-05 的阶段边界止于 Z=−34.5。[房卡](../scripts/levels/p4_e_guard.gd) · [正式流程](../scripts/levels/p4_b_flow.gd) · [回归](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/COVERAGE.md)

2026-12-07 最终基线采用八敌六活、D05 B（移动 0.60／受伤 0.75 格）及同枚合格弹真正同刻先判可受伤玩家。各试验入口及原工程数据保留。P4-F 获准接续主动 CP-03 与 R6。[最终归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-e/ARCHIVE.md)

### P4-F 存档时钟与区域衔接

原 P4-F v1 定时版在守护激活时记录本代绝对开战时刻，在第 30 秒按绝对逻辑时刻发出终态。RunRecovery 保存一份原始终态用于当局回返，只在构建版本一快照的副本中转换为守护历时；已载入的版本一快照可直接复用。原有完整度、资源、房间、时长等语义检查继续生效。两个主动可选点先验证并发布候选，再提交当前生命、资源回执和门禁。P-03 单向替换 PROCESS，关闭旧账户，在 CORE ACCESS 重组完成后恢复控制。[存储证据](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/storage/README.md) · [完整工程](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f/README.md)

正式 F5 使用 v2 检查点，记录 R5 开战及最终波清场的绝对时刻、实际完整度和波次，支线完成与扩容分别落档。继续旧档先按 v1 的时长及世界规则验证，再在下一次确认时写 v2。[P4-F-R01](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-f-r01/README.md)

### P4-G · 同一战斗时钟、胜利授权与存储

P4-G-R01 正式主线在 CampaignUI 收到非回声 E 输入后直接调用同一 RunRecovery 发布事务，界面以非模态提示回执。P-02 在成功换区后登记未保存的 CP-02。R6 入口在任务正式部署、准备区封返时登记未保存的 CP-03。登记只改变世界当前状态，不触发磁盘或资源账本。P3 恢复隔离试件保留原预览和显式跳过接口。v1/v2 字段与严格校验未修改。[DEC-128](DECISIONS.md#dec-128) · [实际事务](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g-r01/COVERAGE.md)

PandaCore 向 GameSession 提供下个绝对动作时刻、逐发计划与实际射击。CombatWorld 仍统一计算运动、Y 抵消、净化、保护与同刻终态。阶段切换在一组真实接触结清后推进；必要 S-V02 用 Deployment 的有序候选、安全重查与完整预警。B 房的 RoomMission 以 III 归零、玩家存活作终态依据，允许非必要 N04 存活。CoreBody 的移动实体、CombatWorld 的受击截面、挂点与真实投影各自独立，BossView 直接消费实际保护者与已锁三线，HUD 读取同一血池。[战斗时钟](../scripts/combat/panda_core.gd) · [逐组验证](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/combat/README.md)

胜利时截断当步路径与资源时钟。正式 Flow 将本代战斗权威提交给 RunRecovery，锁定威胁后释放 B.ROOT 并尝试同槽完成记录。磁盘拒绝时维持当局胜利，可在原窗口单独重试发布。继续沿用 v1/v2 校验与旧扩容权益。P5 可分别订阅 victory_locked、final_root_released 与 completion_recorded 三个实际结果。[阶段与回滚](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/routes/README.md) · [终局事务](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-g/completion/README.md)

### P6-C · B05 蓄力材质

[BossView](../scripts/world/boss_view.gd) 在绑定 CORE 模型时读取三个发射端各自的满亮强度，同帧将发光倍率设为零。实际蓄力信号只切换倍率，结束和解体时熄灭。避免首次蓄力时切换着色器变体。材质实例归本次模型持有，未修改 P2 冻结资产。Boss 攻击时钟、预警线、实际弹道与碰撞均不读取这个表现状态。[实窗对照与测试边界](evidence/p6/ARCHIVE.md)
