# 六组 F6 实战、双率回放与设备负载

Godot 4.7.2 编辑器打开 [lab.tscn](../../../../tools/p4_a/lab.tscn)，按 F6 运行当前场景。数字键 1～6 开始或切换，WASD 移动，鼠标瞄准，左键持续射击，右键净化，空格闪避。R 重开当前组，Esc 回到选择页。试件显示任务状态、仍存活的必要敌人、弹数、最近的命中／抵消／受伤和正式生命能量条。六组使用独立 R4 房壳，每次重开由同一 GameSession 关闭旧代并新建房间。

| 键 | 目标与观察点 |
|---|---|
| 1 | 击破左侧的 N01、中央的 N02 和右侧的 N03。对照单颗 Y、全角 60° 五颗 N 和环形 YNYN，尝试用白弹抵消 Y。 |
| 2 | 在四向 N03-R 的旋转火力下生存并击破圆柱。观察停发时仍在飞行的旧弹及下一轮的角度。 |
| 3 | 击破追击中的 N04、N04-S。靠近白锥试射后，从侧面移动或闪避绕到黑体一侧，注意接触伤害与伤后免伤。 |
| 4 | 先观察地面括号及重组反馈，等子代出生后击破复制源并清场。R 重开后可立即对准源持续射击，比较必要名单和胜利时刻。源累计、同时存活、房间上限均为 2。 |
| 5 | 先射击两侧受护目标，观察白体、网格罩和来源粒子。击破后方黑核，再击破两侧 N01、N02。 |
| 6 | 在混合旋转、交错定点弹和追击下清场。核心保护复制源，真实子代独立追击。可在移动中配合射击、闪避、净化与擦弹管理能量。 |

[六组的坐标、首发相位和实际覆盖参数](../../../../tools/p4_a/encounters.gd) 使用本批试验值。混合组的核心、复制源、转子、N01、N04 分别采用 4、5、8、4、5 HP，以便在一次试玩中观察解保、复制、消弹、回能和清场。子代使用 N04 的默认配置。第 4 和第 6 组的复制源均在 1.8 s 首次预约，此后间隔 3 s，预告 0.9 s。默认发射、受击、保护、转向与预算均实际生效。

## 自动化操作

最终整合后，第 7 次回放在 30／144 两个模拟显示率各执行 3,793 步与 40 项断言，显示帧分别为 1,897／9,104。逐档解压再比较，两份完整 JSONL 各 10,626 行、24,381,807 字节，SHA-256 为 `ad1c1dc342e9a8b2d367683f73e5b4469bfc68b1e2708905d0d52eac95b41aaa`。运行工程清单含 310 个文件，涵盖基线导出的 assets、data、scripts、scenes，正式 project.godot 和本批试件。每项记录副本原始字节散列，引擎缓存可按公开输入重建。[双率与断言](replay-07/comparison.json) · [字节比较](replay-07/bytes.json) · [30 档完整结果](replay-07/30/results.json) · [30 档轨迹](replay-07/30/trace.jsonl.gz) · [144 档轨迹](replay-07/144/trace.jsonl.gz) · [干净工程清单](public-project.json)

[回放脚本](../../../../tools/p4_a/replay.gd) 使用试件自己的数字键、R、Esc 入口及正式 Cleaner 的重放输入采样，按实际相机投影把瞄点转换成鼠标位置。每个真实 physics_frame 以 1/60 s 调用正式会话推进一次。真实创建弹丸、付费、连续碰撞、击破和任务终态均由工程结算。第 3 组沿切线绕盾，第 4 组先等两只子代出生，第 6 组走外围路线，在两处预定输入帧按下闪避及净化。另在有预告时按 R，记录预约撤销、旧房释放及新代次。

每步记录玩家输入／运动路径、敌人稳定键／实际姿态／生命／保护关系、全部存活弹丸逻辑字段、部署快照、任务、能量及代次。战斗观察、账户流水、部署事件和代次事件逐条记录，向量和变换分量完整展开。仅将经对象身份断言的进程局部会话 ID 编码为稳定发送者 GameSession，显示对象由弹号及逻辑数据标识。运行器压缩整条 JSONL，并对解压前的原始字节计算 SHA-256。

六组依次在 500、610、391、680、395、1097 步达到真实歼灭，剩余生命分别为 1、2、5、5、4、2。第 4 组共三个必要目标，第 6 组共六个，含一只实际出生的子代。每档 242 次射击付费、1 次闪避、1 次净化和 27 次擦弹入账。用户六组操作体验和 ChatGPT 固定提交复审待执行。

## 原生窗口和混合负载

最终第 4 轮使用与 replay-07 相同的 310 个工程输入，逐项复核散列。RTX 5060 Laptop GPU、Vulkan、Forward+，实际窗口与纹理均为 1920×1080、4×MSAA。420 个物理步中的峰值为 7 个存活敌人及 40 枚实弹，结束时玩家 2 HP、任务仍活动。418 个帧间隔的均值折算约 59.97 FPS，P50／P95／P99／最大为 15.674／29.776／31.724／34.705 ms。101 个间隔超过 16.67 ms，58 个超过 25 ms。P95 和 P99 均超出 D02 门槛。12 轮重开均释放旧房、战斗和部署对象，关闭旧账户，孤儿节点始终为 0。本次采集属于 P4-A 的短时设备基准，P6-C 仍需正式关卡与长期负载验收。[设备、分位和释放明细](window-04/window.json) · [原始帧间隔](window-04/frames-us.csv) · [逐物理步负载](window-04/ticks.csv)

[基础火力窗口](window-04/mode-1.png) · [旋转弹幕](window-04/mode-2.png) · [追击与绕侧](window-04/mode-3.png) · [复制预告](window-04/mode-4.png) · [核心及两个受护目标](window-04/mode-5.png) · [混合战斗](window-04/mode-6.png)

[窗口程序](../../../../tools/p4_a/window.gd) 直接启动 Vulkan Forward+ 的 1920×1080 内容与窗口，4×MSAA，模拟 60 Hz，显示限 60 FPS，保留设备 VSync。先截取六组实际画面，再运行第 6 组的真实攻击、复制、保护、移动、输入和弹丸视图。热身 120 物理步，取接下来 420 步。间隔由相邻 frame_post_draw 的单调时钟差得出，分位点取向上秩次。最后反复部署并返回菜单 12 次，用弱引用、账户状态及节点监视器检查释放。

第 1 次回放因 GDScript 要求显式声明 WeakRef 类型而加载失败。第 2 次回放前五组通关，第 6 组在原混合配置下死亡。保留死亡和失败轨迹。第 3 次在混合试件的有限生命配置和外围操作路线下，双率均通关。第 4 次补入预告中的 R 重开与来源朝向修订，第 5 次复测同刻净化与新生 Y 的结算。首轮窗口压力移动路线在 6.438 s 死亡，真实弹丸随终态退出；调整外围路线后重新测量。窗口第一轮与其他 P3 回归重叠。每轮真实等待及实测结果均留在对应输出中。

[回放加载错误](replay-01/30/engine.log) · [混战失败轨迹](replay-02/30/trace.jsonl.gz) · [首次六组完整通过](replay-03/comparison.json) · [重开专项合入](replay-04/comparison.json) · [结算修订后对照](replay-05/comparison.json) · [首轮窗口失败](window-01/window.json) · [外围采样](window-02/window.json) · [整合后采样](window-03/window.json)

第 6 次回放覆盖同刻新生体接触先结算再首发。第 7 次合入存活射手同刻抵消和可选目标终态回收后，两档再次取得相同轨迹。第 6 与第 7 次的 30 档完整轨迹仅在第 2 组 7.5 s 的六行观察顺序不同，涉及四颗敌弹出生、一次既有接触及对应免伤事件；各物理步快照一致。[第 6 次完整字节对照](replay-06/bytes.json) · [第 7 次完整字节对照](replay-07/bytes.json)

## 复现

在本批固定提交的干净工程打开前，先导入资源。将环境变量 GODOT_EXE 指到 Godot 4.7.2 Stable 的可执行文件。输出目录须为新目录。回放运行器会为每个进程设置独立 APPDATA 和 LOCALAPPDATA。

```powershell
$project = $PWD.Path
$profile = (New-Item -Type Directory build/p4a-repro-profile).FullName
$env:APPDATA = $profile
$env:LOCALAPPDATA = $profile
& $env:GODOT_EXE --headless --editor --path $project --import
python tools/p3_f/run_chain.py --godot $env:GODOT_EXE --project $project --script res://tools/p4_a/replay.gd --out build/p4a-repro-dual
$out = (New-Item -Type Directory build/p4a-repro-window).FullName
& $env:GODOT_EXE --path $project --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --log-file "$out/engine.log" --script res://tools/p4_a/window.gd -- $out
```
