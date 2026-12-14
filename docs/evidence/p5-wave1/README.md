# P5 Wave 1 · PURGE 试玩与验收

> 本页为历史记录。执行旧版试玩或复测命令需另行检出[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。正常游玩请按[正式版说明](../../../README.md)启动。

本页保留首轮固定版本的测试记录。用户已接受 P5-A/B/C。[两项复审修订及最终复验](FINAL.md)

在仓库根目录双击 `PURGE-Playtest.cmd`。每次启动生成独立试玩槽和设置文件。可用本机 Godot 4.7.2，也可通过 `GODOT_EXE` 指定引擎。游戏内用 WASD、鼠标左键和右键、空格、E、Esc。

| 启动选项 | 推荐验收 |
| --- | --- |
| 1 · 空槽 | 看 PURGE 主菜单、设置和普通鼠标指针。选择开始新游戏，体验 INITIALIZATION 和 T1/T2，进入 CORRUPTION 后按 E 接管，再到中央 CP-01 按 E 记录。 |
| 2 · CP-01 | 点继续，传输至 DATA。看 R1 文件提示、R3 净化进度和再感染预警。 |
| 3 · CP-02 | 点继续，传输至 PROCESS。通过 R4 后看 R5 三波及节点六段完整度。R5 后向东进入 R5-S，清完两波、净化 F、接近晶体，核对第六格。 |
| 4 · CP-BOSS | 点继续进入 CORE ACCESS，向北入场。看单一生命条、阶段及第二阶段保护提示。战败后重新执行，从战前点重打三阶段。胜利后查看报告。 |
| 5 · 完成档 | 从主菜单重开 SYSTEM RESTORED。核对保存结果与禁用的继续入口。 |

## 实际截图

- [PURGE 主菜单](screens/01-desktop.png) · [设置](screens/02-settings.png) · [开场](screens/03-initialization.png) · [暂停](screens/04-pause.png) · [CORRUPTION](screens/05-corruption.png)
- [R3 净化](screens/06-R3.png) · [R5 守护](screens/07-R5.png) · [R5-S 支线](screens/08-R5-side.png)
- [实际失败与恢复位置](screens/08b-failure.png) · [PANDA CORE](screens/09-core.png)
- [完成档保存失败后的胜利报告](screens/10a-report-pending.png) · [保存成功后的报告](screens/10-report.png)

## 工程验收范围

本批实现 P5-A 软件、设置、真实存档菜单，P5-B HUD、任务、检查点回执、暂停与失败，P5-C 教学、五幕流程和终局报告。引擎回放与原生输入验证见 [测试日志](../../TEST_LOG.md)。P4 的用户验收补记见 [P4-H](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/README.md)。用户视觉验收与 ChatGPT 固定提交独立复审待完成。

| 验证 | 结果与原始记录 |
| --- | --- |
| Windows 正式全线 | 163 项通过，15,091 个回放步骤。实际领取 F，R6 失败后由 CP-03 恢复六格，再完成三阶段。检查点及终局额外验证存储代次冲突拒绝与随后重试，终局重写没有重复结算。[Windows 全线断言](checks/native-six.json) |
| 五格支线省略 | 143 项通过，12,856 个回放步骤。CP-02、CP-03 隐式跳过，未领 F，通过三阶段并得到真实完成档。[无界面全线断言](checks/headless-five.json) |
| 菜单、恢复与原生输入 | 无界面 17 项、Windows 21 项通过。覆盖非法跳过、坏档／版本不兼容／读取故障、CP-01 继续、主动重载和返桌面确认。120 DPI 下验证 1000×800 留边、有效坐标点击、黑边不改变瞄准及原生焦点切换。[菜单日志](checks/menu-headless.log) · [原生输入日志](checks/input-120dpi.log) |
| 设置页显示切换 | 在设置页实际选择 2560×1440 全屏，再切回 960×540 窗口。全屏禁用窗口尺寸选择，切回后有效并写入独立配置。[显示切换日志](checks/display-switch.log) |
| D02 代表性负载 | RTX 5060 Laptop GPU、Godot 4.7.2、1920×1080 客户区、Vulkan Forward+、4×MSAA。确定性回放期间关闭 VSync 并解除帧率上限，取 Boss 战前 900 个绘制完成间隔。均值 1.672 ms、P95 2.597 ms、P99 3.594 ms，峰值 52.290 ms。该数据为绘制回调间隔，已知压力风险和正式 1080p/60 性能门槛留至 P6-C。[原始数据](checks/boss-draw-1080p.json) |

整线检查记录确认替换场景释放旧房间、关闭旧资源账户，报告返回软件后释放最终房间。长期稳定性、其他 DPI 条件、守护节点毁坏时的实际读感与人工艺术验收继续待测。读取异常的本批覆盖使用缺失记录文件，事务拒绝使用真实存储的指纹保护分支。P4-H 的系统文件锁证据仍保留。

P5-D、E、F 所需事件、音频总线及本地候选音源已登记。三维终局演出、正式音效、环境音及单轨音乐接入等待对应批次。PV-RISK-011 和 P6-C 的综合性能验收继续开放。[工程接口](../../GAME_ARCHITECTURE.md#p5-wave-1-软件会话和表现接口) · [资源来源](RESOURCES.md)
