# P6 工程复核

> 本页为历史记录。执行旧版试玩或复测命令需另行检出[清理前的完整工程](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8)。正常游玩请按[正式版说明](../../../README.md)启动。

复核对象见[总表](ARCHIVE.md)。使用 Windows x64、Godot 4.7.2 Stable 控制台程序、Python 3.12 标准库和 Git。令 `$godot` 指向引擎的绝对路径，`$out` 指向工程外的全新绝对目录，以下命令从待核提交的独立克隆根目录执行。测试脚本放在 [tools/p6](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6)。所有操作只用隔离试档。

## 干净工程与机制

```powershell
New-Item -ItemType Directory $out -ErrorAction Stop
$env:APPDATA = $out
$env:LOCALAPPDATA = $out
git rev-parse HEAD
git fsck --full --no-dangling
git status --porcelain
& $godot --headless --path . --import
& $godot --headless --path . --quit-after 90
foreach ($stage in 'empty','data','process','core','report') {
    & $godot --headless --path . --quit-after 30 --script res://tools/p5_wave1/practice.gd -- $stage
}
python -X utf8 tools/p6/assets.py $godot . "$out/assets"
python -X utf8 tools/p3_c_final/finite_height.py --project . --godot $godot --out "$out/finite"
python -X utf8 tools/p6/regress.py $godot . "$out/checks" --workers 3
$cost = "$out/cost".Replace('\','/')
New-Item -ItemType Directory $cost -ErrorAction Stop
& $godot --headless --path . --fixed-fps 60 --script res://tools/p6/replay_cost.gd -- $cost "$cost/slot" readback
git status --porcelain
```

`assets.py` 从被测版 Git 树枚举工程入口、assets、data、scenes/game、scenes/player、scenes/world 和 scripts，沿显式 res:// 引用纳入目录外依赖及对应元数据，对每个文件复算 Git blob，另列 SHA-256。按该版本核对媒体导入元数据、已登记音效、字体与背景，Godot 逐件加载脚本、材质、场景和媒体。许可用途以文档登记为准。仅供测试的文件及 docs 历史附件不计入正式运行载荷。按版本比较时不要求 P4-H 含 P5 添加的音频、桌面或字体。

`regress.py` 每项独立进程，60 Hz 物理，固定 60 显示回放。只并行无界面项，默认单进程串行。退出码、错误、警告和逐项判断一起检查。原始输出只在本机保留，公开 [checks.json](checks.json) 每个断言按用例、说明、布尔结果排列，秒数为工具耗时。另有[正式路线与专项观察](routes.json)。静音或专项驱动不能替代人的手感和难度判断。

## 历史恢复

另从完整历史克隆到不含缓存的新目录 `$old`，只在该副本分离检出 [P4-H](https://github.com/FreeGiv1ng/NieR-Panda/commit/3c13815ae76378b2b9a3a3bf86a2e2c8c939816d)。不要混用当前缓存、存档或运行资产。

```powershell
git -C $old switch --detach 3c13815ae76378b2b9a3a3bf86a2e2c8c939816d
git -C $old fsck --full --no-dangling
$d = "$out/history".Replace('\','/')
New-Item -ItemType Directory $d -ErrorAction Stop
$env:APPDATA = $d
$env:LOCALAPPDATA = $d
& $godot --headless --path $old --import
& $godot --headless --path $old --quit-after 90
python -X utf8 tools/p6/assets.py $godot $old "$out/old-assets"
& $godot --headless --path $old --fixed-fps 60 --script res://tools/p4_h/route.gd -- $d "$d/slot" main omit
```

将生成的两件二进制记录与该版 [omit-30](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/routes/omit-30) 同名 gzip 解压字节比较。首次导入会在旧版生成当时未排除的证据导入文件与 UID，不回写历史。对照[实测摘要](history.json)。

## 实窗与测量

Windows 实窗逐项串行。原生计时不加 `--fixed-fps`，不截图。实际 P6-C 使用本机已有且已登记的 8-bit 课程试听清单，`$manifest` 为该清单的绝对路径。没有本机清单时省去 `music $manifest`，验证公开版缺曲静默，记录为另一种负载。测试入口逐曲要求用途、许可引用及 SHA-256，复用正式播放器及其内容校验。未提供任何外部录音或清单。

```powershell
foreach ($case in 'default','cap60','muted','input','audio','tips') {
    $d = "$out/$case".Replace('\','/')
    New-Item -ItemType Directory $d -ErrorAction Stop
    $env:APPDATA = $d
    $env:LOCALAPPDATA = $d
    $script = @{'input'='p5_wave1/check'; 'audio'='p5_wave2/audio_check'; 'tips'='p6/tips'}[$case]
    if ($script) {
        & $godot --path . --max-fps 120 --script "res://tools/$script.gd" -- $d
    } else {
        $opts = @()
        $route = @('formal','all-retry')
        if ($manifest) { $route += @('music',$manifest) }
        if ($case -eq 'cap60') { $opts = @('--max-fps','60') }
        if ($case -eq 'muted') {
            $opts = @('--disable-vsync','--fixed-fps','60')
            $route = @('formal','omit','mute')
        }
        & $godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1920x1080 @opts --script res://tools/p6/performance.gd -- $d "$d/slot" @route
    }
    if ($LASTEXITCODE) { throw $case }
}
```

静音回放只核对主总线静音和交互结局。音频专项使用自有的一秒循环测试信号，生成的音效采样留在本机。像素专项在相同相机、灯光和模型下比较灭、亮、灭三帧。

## 独立复算

```powershell
python tools/p6/timing.py docs/evidence/p6/continuous.csv.gz
python tools/p6/timing.py docs/evidence/p6/after-cap60.csv.gz
```

按 `RenderingServer.frame_post_draw` 的单调时钟差采集，首个活动帧从前一绘制计算。按区间末端的房间、流程、阶段和状态归类，含初始化、传输、重试与演出，保留所有长帧。CSV 的 `us` 是完整绘制间隔，`combat_us` 仅表示最近一次逻辑步的战斗计时。能量乘 100 取整，`shots` 含双方，`b05` 为蓄力、锁线及末次发射后 0.55 秒内，含结束前未完成的蓄力。统计用整数微秒，排序取第 ⌈N×p⌉ 项，FPS＝N×1,000,000÷总微秒。JSON 另列受控帧、无弹受控帧及蓄力起点。传输时间从首个抽离样本到首个脱离重组并恢复控制的样本。无显示器实际呈现时间或逐帧驱动归因。

先核对 `device.draw_gaps`、`device.window`、三阶段样本数与蓄力次数，再判断该次实测是否覆盖整线。回放退出成功只说明脚本内的检查通过。首次修正后默认组 `after-default` 在流程继续时缺少绘制样本，整轮保留作诊断。复测 `continuous` 单独统计。各组 `sha256_csv` 按原始 CSV 解压字节计算。分组字段和长帧由上面的命令复算。归档另按 `suspended=0` 统计 control，追加 `shots=0` 得到 idle，按 `b05` 从 0 变 1 的行号和微秒列出起点。
