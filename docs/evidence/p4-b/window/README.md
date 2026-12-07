# 四房原生窗口、输入与帧时间

Windows x64、Godot 4.7.2 Stable、RTX 5060 Laptop GPU。渲染使用 Vulkan Forward+、4×MSAA。Windows 客户区、viewport 纹理均实测为 1920×1080，VSync 开启、显示限 60 FPS，正式物理频率 60 Hz。三次独立运行分别负责连续采样、截图和 Windows 消息输入，使用独立用户目录。连续采样期间只在内存中收集绘制间隔与负载，结束后写盘。[采集脚本](../../../../tools/p4_b/window_sampler.gd) · [设备与释放记录](window.json)

| 最终主路线 | 实测 |
| --- | ---: |
| 物理步 / 全部绘制间隔 | 2,370 / 2,350 |
| 热身 120 步后有效间隔 | 2,243 |
| P50 / P95 / P99 / 最大值 | 16.663 / 17.102 / 18.097 / 153.867 ms |
| 超过 16.67 ms / 25 ms | 1,086 / 3 |
| 逐物理步存活敌人与在场弹丸峰值 | 3 / 20 |

间隔取连续两次 `frame_post_draw` 的单调微秒差；上表分位按排序后向上取秩。原始表保留热身期。最长间隔对应第 855 步，回调当时的区域与状态为 R1 抵达重组。两座区域切换、各房任务、真实镜头与弹丸均参与采样。D02 的 P95 超过 16.67 ms，P99 低于 25 ms。PV-RISK-011 继续开放。原 R02 的 17.467/17.970 ms 来自另一组六组遭遇；本批只按本次四房路线解释测量值。[完整帧间隔](frames-us.csv) · [各步负载与镜头](ticks.csv) · [分位、超限计数及按房峰值复算](audit.json)

T1、T2、R1、R2 的步末存活敌人峰值分别为 1、2、3、3。弹丸峰值分别为 3、20、7、6，包含玩家弹。场景跨区域替换时检查了旧房间与旧 CombatWorld 的弱引用、旧能量账户的关闭状态及孤儿节点数，结果均符合预期。其余步行门槛复用同一区域会话。修复存档回返门禁前的首次独立实窗采样 P50/P95/P99/最大为 16.664/17.071/18.087/146.221 ms，原始数据保留。[首次采样](first/window.json) · [首次原始间隔](first/frames-us.csv)

截图进程独立运行整条路线并通过检查，保存 23 张 1920×1080 原始 PNG。可查看 [T1 首房](screens/T1-battle.png)、[T2 第一类环弹](screens/T2-ring-y.png)、[第二类环弹](screens/T2-ring-n.png)、[主动确认](screens/checkpoint.png)、[抽离](screens/extract.png)、[重组](screens/reconstruct.png)、[R1 阵容与文件](screens/R1-battle.png)、[R2 开战](screens/R2-battle.png)、[H-01 侧舱](screens/LINK-02-bay.png)、[H-02 侧舱](screens/LINK-03-bay.png)和[交付边界](screens/LINK-03-boundary.png)。全部截图、引擎结果及写图返回码见[窗口采集记录](screens/window.json)。

另一进程通过项目的实际默认启动场景进入 T1，核对窗口句柄归属后向该窗口投递 11 次 Win32 消息。鼠标瞄射击杀正式 N01，D 键与空格产生横移和闪避，两次 Esc 打开暂停并恢复控制。实测水平最大位置 X=3.9733，最终目标 HP 为 0，T1 任务成功。输入来源是定向的 Win32 消息；用户集中试玩单独登记。[Windows 消息](native-input/window-input.json) · [正式会话实收结果](native-input/engine-input.json) · [可复跑驱动](../../../../tools/p4_b/native_input.py)

可从已导入的固定工程分别重跑。每种模式均先创建新的输出目录，并使用独立 APPDATA 和保存槽。执行 `Godot --path . --resolution 1920x1080 --rendering-driver vulkan --max-fps 60 --script res://tools/p4_b/route.gd -- <输出目录> <单独槽路径> window`。最后一个参数换成 `screens` 即取图。原生消息检查使用 `py tools/p4_b/native_input.py --godot <Windows图形版Godot可执行文件> --project . --out <新的输出目录>`。
