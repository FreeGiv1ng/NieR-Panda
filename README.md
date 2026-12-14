# NieR:Panda

**2007 年，一台被感染的个人电脑。你在 PURGE 里按下「开始新游戏」，成了深入系统的查杀单元 CLEANER。**

NieR:Panda 是一款中文单人俯视角 3D 弹幕射击游戏。中央支持中断后，你要在弹幕间清理文件、守住节点，最后切断 PANDA CORE 对系统的控制。PURGE 是游戏里的虚构软件，查杀、感染和修复都发生在游戏世界中。

## 下载与运行

**[下载 v1.0.0 Windows x64 免安装版](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/NieR-Panda-v1.0.0-windows-x64.zip)** · [校验文件](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/SHA256SUMS.txt) · [发行说明](https://github.com/FreeGiv1ng/NieR-Panda/releases/tag/v1.0.0)

2026-12-14 正式发布。玩家请选择上方 ZIP。GitHub 自动提供的 Source code 压缩包供开发者使用。

```text
c42cfc70174e7dc6c40d5400ca2382bee27a309c4bc115b7e3adc0e6a93de45c  NieR-Panda-v1.0.0-windows-x64.zip
```

1. 使用 64 位 Windows、支持 Vulkan 的显卡和驱动，准备键盘和鼠标。实测设备与覆盖边界见[验收记录](docs/evidence/p7/README.md)。
2. 完整解压，保留同目录的 `NieR-Panda.exe` 与 `NieR-Panda.pck`。双击 EXE 即可离线游玩。程序未做代码签名，可用 PowerShell 的 `Get-FileHash .\NieR-Panda-v1.0.0-windows-x64.zip` 核对下载。
3. 在 PURGE 查杀中心选择「开始新游戏」。默认窗口 1280×720，可在设置里切换分辨率、全屏和音量。**公开版有战斗音效和四区环境声，背景音乐轨静默。**

## 操作

| 输入 | 用途 |
| --- | --- |
| W A S D | 移动，能边后退边朝前射击 |
| 鼠标移动 / 左键 | 瞄准 / 按住连续射击 |
| 空格 | 沿移动方向闪避，静止时沿瞄准方向闪避 |
| 鼠标右键 | 以机体为中心释放净化脉冲，清理感染和可抵消弹幕 |
| E | 确认接管提示、记录检查点、启动可用的传输装置 |
| Esc | 暂停后可查当前任务，也可返回上层窗口或跳过终局演出 |

**第一次进场时，试着朝橙色弹射击。** 白色玩家弹能和它一对一抵消。深紫色弹会穿过射击和脉冲，需要走位或闪避。三种动作共用能量，持续开火会让你失去下一次闪避的机会。遇到密集弹幕前，松开左键，留一点余量。

## 一次查杀里的选择

- **四区九房。** 从 SCAN 教学进入 DATA、PROCESS 和 CORE。文件叠随污染错位，守护阵列会逐段熄灯。战场外的变化也能告诉你系统正在经历什么。
- **清敌、净化和守护。** 数据区要找感染源，进程区要拦截三波敌人。守住节点后可去东侧支线恢复文件 F，把生命上限从五格提到六格，也可以直接北上。
- **一次性检查点。** CP-01 与战前点必须记录，CP-02 与 CP-03 可跳过。想在失败后保留第六格，先拿 F，再按 E 记录 CP-03。已经写下的五格快照不会自动更新。
- **三阶段终战。** 观察保护核心和三香锁线。失败后从战前重新挑战。通关并保存成功后，从「查看查杀报告」重读结果。

游戏只有一个本地存档槽。退出后从最近成功记录的位置继续。存档在 `%APPDATA%\Godot\app_userdata\NieR-Panda\campaign\checkpoint\`，设置在 `%APPDATA%\Godot\app_userdata\NieR-Panda\purge_settings.cfg`。同一用户运行源码和发行版可能共用存档，开始新游戏前请留意覆盖提示。

## 从源码运行和打包

使用 **Godot 4.7.2 Stable 标准版**、GDScript、Forward+、Vulkan 和自定义着色器。三维资源已导入工程，无需重新制作模型。准备 [Godot 编辑器及同版本标准导出模板](https://godotengine.org/download/archive/4.7.2-stable/)。只运行源码时可省去模板。用编辑器打开根目录的 `project.godot`，首次导入后按 F5。正式主场景为 [campaign.tscn](scenes/game/campaign.tscn)。

用 Git、Python 3.12 以上和 Windows PowerShell 从干净克隆打包。先在 Godot 安装匹配模板，把下方引擎路径换成本机控制台程序的位置。

```powershell
git clone --branch v1.0.0 https://github.com/FreeGiv1ng/NieR-Panda.git
Set-Location NieR-Panda
$godot = 'C:\Godot\Godot_v4.7.2-stable_win64_console.exe'
python -X utf8 tools/p7/package.py $godot dist/local
```

上述命令检出已验收的发行标签。输出目录需尚未创建。脚本执行导入和 Release 导出，核对资源、Windows 版本信息及许可，再输出 ZIP、SHA-256 和逐项清单。历史复测脚本随发行标签保存，复测方法见 [P7 证据](docs/evidence/p7/README.md)。

## 资源与项目文档

项目由 FreeGiv1ng 独立制作。模型、程序化几何、PURGE 图标及 36 个合成声音来自项目制作流程，桌面湖景使用 ImageGen 生成。[视觉与字体出处](docs/evidence/p5-wave1/RESOURCES.md) · [声音登记](docs/evidence/p5-wave2/RESOURCES.md)

发行包随附 [Godot 引擎许可](tools/p7/Godot-LICENSE.txt)、[第三方声明](tools/p7/Godot-COPYRIGHT.txt) 以及 [Noto Sans SC](assets/ui/purge/fonts/Noto-OFL.txt) 和 [IBM Plex Mono](assets/ui/purge/fonts/Plex-OFL.txt) 的 OFL 文本。历史课程试听的音乐及外部音效未获本次公开发行授权，均不随包提供。项目整体未授予开源许可证，各组件保留各自的许可条件。

[正式发布与结项记录](docs/evidence/p7/RELEASE.md) · [项目技术报告](docs/PROJECT_REPORT.md) · [设计文档](docs/GDD.md) · [关卡设计](docs/LEVEL_DESIGN.md) · [系统架构](docs/GAME_ARCHITECTURE.md) · [开发路线](docs/ROADMAP.md)

[验收与复审索引](docs/evidence/README.md)按阶段列出历史试玩、用户验收、工程回归和独立复审，P2～P4 的原始证据和旧版测试入口可从[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)查阅。
