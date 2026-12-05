# P2-E.1-R1 四房型 · 同机位尺度与运动复验

本次 Codex 在 Godot 4.7.2、Vulkan Forward+、RTX 5060 Laptop GPU 的 1920×1080、4× MSAA 视口实拍。用户艺术验收针对[首轮画面](../../rooms/FIRST_LOOK.md)。首轮与 R1 使用相同的完整不透明墙、机位、灯光、实体根点、运动路径和速度。

![四房型 R1 渲染](comparison.png)

| 房型 | Y、N 首轮主体投影宽×高（px） | Y、N 本次主体投影宽×高（px） | R1 原图 |
| --- | --- | --- | --- |
| S | 23.69×23.70 | 52.41×52.44 | [全景](overview-S.png) |
| M | 19.13×19.14 | 42.33×42.35 | [全景](overview-M.png) |
| L | 16.05×16.05 | 35.50×35.52 | [全景](overview-L.png) |
| XL | 13.82×13.82 | 30.57×30.59 | [全景](overview-XL.png) |

表中值取综合布置下球体 Body 实际网格顶点的投影包围框，Y/N 同高同深。中央格心单体样位与综合布置的深度略有不同。四房相机和格数、除 Y/N 外五种实体的位置及投影与首轮逐项一致。[运行时几何](geometry.json) · [新旧完整值](comparison.json)

下图每个裁片取同一房型的中央样位，保留原生像素。黑球和白弹提供对照，暖橙和深冷紫两种实心弹体在 XL 中仍能据亮度、色相区分。每个模型使用真实的入场高度。球形敌人根点位于底部，与飞行高度为 0.58 的弹丸透视深度略异；正式世界直径使用网格和实例变换单独测定。

![四房型实体尺度新旧对照](scale.png)

## 原速与间隙

上排为首轮，下排为 R1，左 L、右 XL。视频重复播放三个完整周期，各 1.6 秒，60 fps 共 288 帧，已完整解码。两房共 192 个实际采样的时刻、世界中心与屏幕中心和首轮完全一致。白弹与两颗敌弹的往返速度分别为 16、5、5 格/秒。Y/N 的中心距始终 1.40 格，表面间隙从 1.00 变为 0.515 格。球心扫描线上 RGB 各通道距空场均小于 24/255 的连续间隙，L 从 39～40 px 变为 19～20 px，XL 从 33～34 px 变为 16～17 px。本段中两种弹的色块与中间的地板均可见。[原速新旧对照 MP4](motion-compare.mp4) · [R1 无损 APNG](motion.png) · [逐帧位置](motion.json) · [逐像素检查](raster.json)

## 墙边与角落

本次采集 308 条记录，含首轮 292 个样位及新增的 16 个相切对照。图中每房从左到右依次为近墙旧根距、近墙相切、近左角旧根距、近左角相切，每组均先 Y 后 N。旧根距 0.20 格会使 R1 球体进入墙体，近墙外晕在白墙顶缘可见细小的同色覆盖。相切对照按实际主体半径 0.4425 格将中心移回净场内，近角同时与两个内壁平面相切。上述两组仅作视觉诊断。

XL 中两种弹分别单独占据同一近墙样位，0.20 格处各有 608/901 个主体投影像素未被遮挡；相切处各有 859/898 个。近左角对应 557/941 和 898/941。局部遮挡下仍保留暖橙与深冷紫主体。P3 按正式合法接触边界复验。

![Y/N 近墙及近角相切对照，tan. 表示相切](wall-controls.png)

首轮 M 房与 P2-C 同条件的 36 个参考样本中，本次 18 个 CLEANER／白弹样本的投影、未遮挡面积和色差计数全部复现，另 18 个 Y/N 样本计数随新尺寸变化。CLEANER 朝向及净距原生裁片与首轮逐像素一致。M 空场与归档 P2-B 闭门图差异仍局限于历史准星的 160 个像素。[全部样本](samples.json) · [七种实体裁片](contacts.png) · [CLEANER 对照](cleaner.png)

## 复现

从项目根目录执行。图形脚本须指定新的空目录。最后两个工具使用 Python、Pillow 和带 libx264 的 FFmpeg。归档测试以独立空缓存、独立用户目录和无插件工程运行 Main、P2-A～E 各入口及相关技术检查，共 11 项；新副本重复生成的几何记录与成片使用的数据逐字节相同。[干净回归](regression.json)

```powershell
$raw = Join-Path (Get-Location) ('build/r1-captures-' + [guid]::NewGuid())
$out = Join-Path $raw 'review'
& $godot --path . --rendering-driver vulkan --resolution 1920x1080 --script res://scenes/visual_tests/p2_e/capture.gd -- $raw
python tools/p2_e/compare_rooms.py $raw $out
& $godot --path . --headless --script res://scenes/visual_tests/p2_e/check_rooms.gd -- (Join-Path $out 'geometry.json')
Copy-Item -LiteralPath (Join-Path $raw 'motion.json') -Destination $out
python tools/p2_e/review_orbs.py docs/evidence/p2-e/rooms $raw $out --ffmpeg $ffmpeg
```
