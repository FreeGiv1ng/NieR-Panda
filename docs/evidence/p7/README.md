# P7 · v1.0.0 Windows x64 正式发行与验收

2026-12-14 · [项目报告](../../PROJECT_REPORT.md) · [发布与结项记录](RELEASE.md) · [归档决策](../../DECISIONS.md#dec-138)

**P7 已完成，项目正式结项。** 用户最终发行验收及 ChatGPT 合并独立复审均已通过，无新增阻塞项或必要修订项。已发布 [v1.0.0](https://github.com/FreeGiv1ng/NieR-Panda/releases/tag/v1.0.0) 并回读两份附件。以下实测来自候选阶段，正式发布未重新打包或重复游戏测试。

| 对象 | 取证范围 |
| --- | --- |
| [启动基线 de5643cb4028788979093374baaf5c4e7cab9991](https://github.com/FreeGiv1ng/NieR-Panda/commit/de5643cb4028788979093374baaf5c4e7cab9991) | 用户确认 P0～P6 已验收。[P6-P](../p6-env/README.md) 已通过实际体验及远程增量源码和证据复核，无新增阻塞或必要修订。 |
| [制包提交 19bb26b4e4b4cdfeb8a4e3c8437ca1528ae48d2f](https://github.com/FreeGiv1ng/NieR-Panda/commit/19bb26b4e4b4cdfeb8a4e3c8437ca1528ae48d2f) | 新增导出配置、版本、图标引用、许可与打包工具。没有修改已验收的游戏脚本或美术。后续只更新复核工具、证据及说明。正式标签指向已验收的 [1fdddf9779f1d64139f3657700a48d6d9ec084e4](https://github.com/FreeGiv1ng/NieR-Panda/commit/1fdddf9779f1d64139f3657700a48d6d9ec084e4)。 |
| [正式发行包](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/NieR-Panda-v1.0.0-windows-x64.zip) | 原验收 ZIP 共 48,743,747 字节，GitHub 公开附件下载核对一致。散列只标识这一份文件，重导出的场景二进制可能变化。 |

```text
c42cfc70174e7dc6c40d5400ca2382bee27a309c4bc115b7e3adc0e6a93de45c  NieR-Panda-v1.0.0-windows-x64.zip
```

## A　构建与资源

从本地正式 Git 历史执行 `git clone --no-local`，无引擎缓存、私有插件、外部录音或个人存档。Git 对象检查通过。独立副本首次导入、导出后无跟踪或未跟踪差异。首次组包在 Plex 许可校验处停止，原工作区为 CRLF，干净副本为 LF。确认仅差行尾后按仓库 LF 核验，快进副本重新执行成功。源文件正文不变。[构建、设备启动与资源摘要](build.json) · [包内全部路径和散列](package.json)

- Godot 4.7.2 Stable 标准版，[官方模板](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)下载后按 GitHub 公布的 SHA-256 核对。用 x86_64 Release 模板和[显式资源预设](../../../export_presets.cfg)，EXE 产品名 NieR:Panda，说明含 PURGE，文件和产品版本 1.0.0.0。项目与 EXE 沿用原创 PURGE 徽标，PE 资源含 16、32、48、64、128、256 像素图标。无代码签名。
- [源码检查](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/tools/p6/assets.py)核对 267 个文件并逐件加载 147 项。发行选择 143 项，排除 `main.tscn`、默认房间和两件早期 GLB。保留正式引用的早期 cube、地板、门、供能及脉冲资源。PCK 目录共 267 条，逐条复算校验值，验证映射和完整集合。另在 Release 逐项加载 143 项，失败 0。ZIP 恰含 EXE、PCK、PLAY.txt 和四份声明。读回全部字节与解压文件一致。
- [P2 资产](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md)、[四区几何](../p6-env/assets.json)、[湖景、图标与字体](../p5-wave1/RESOURCES.md)、[音效](../p5-wave2/RESOURCES.md)沿用原登记。36 件 WAV 与原登记集合和散列相符，36 个实际 sample 与导入缓存逐字节匹配。含四区环境声。三首课程试听无个人公开发行依据，批准表为空，未装入音乐、外部音效、测试音、开发驱动、私有清单或联网下载器。未引入项目整体开源许可证。
- 字体声明采用仓库两份 OFL，PLAY.txt 同列 Adobe、IBM 版权。Godot 的 [LICENSE.txt](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt) 和 [COPYRIGHT.txt](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) 来自同版上游，按[引擎分发说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)随包提供。核对值见清单。

## B　说明和验收范围

[根目录说明](../../../README.md)面向玩家及构建者，[技术报告](../../PROJECT_REPORT.md)面向开发者。采用个人独立游戏交付口径。课程答辩、PPT、宣传视频、实机演示和专项截图均已取消，已有历史资料保留。

## C　解压运行及整线

原包解压到含中文与空格的独立目录，程序所在目录没有编辑器、源码或 QA 包。直接启动原 EXE，隔离 APPDATA 和 LOCALAPPDATA，无界面 120 帧及图形窗口 360 帧均退出 0。详细模式确认正式主场景、两种字体、背景、音效、Vulkan 与 WASAPI。两条警告分别为 Vulkan 层清单注册表查询和湖景 RGB8 转 RGBA8，后续设备与纹理正常加载。最初通用检查将任何警告视为失败，后将这两项仅在详细启动模式单列并要求实际加载成功。原警告见 [build.json](build.json)。未做断网抓包或另一台裸机测试。

Release 模板未执行外部 `--script` 探针。整线在另一目录以同字节 EXE 副本启动单独 QA 包，挂载原字节 PCK。QA 只含启动设置及驱动，使用正式场景、物理时钟、隔离存档和输入回放。驱动可模拟一次拒写及点击按钮。已核对 EXE、PCK 与原 ZIP 的 SHA-256。直接入口启动和驱动回放分列，不能替代人工手感。曾修正测试清单行尾和测试包空类缓存，未改发行内容。

| [逐条断言和新进程读档](routes.json) | 步数 / 检查 | 实际结果 |
| --- | --- | --- |
| 五格，固定 60 无界面 | 12,856 / 134 | 未领 F，跳 CP-02、03，跳过纯演出，4/5 胜利。第 2 代恢复 ACCESS 五格，第 3 代重开报告。 |
| 六格，固定 60 无界面 | 15,090 / 154 | R5-S 领取 F，全存，R6 真实死亡后恢复 CP-03 保留第六格，自然结局 5/6。第 4 代恢复 ACCESS 六格，第 5 代重开报告。 |
| 六格，默认实窗 | 15,091 / 164 | 同全存失败路线，真实音效及环境声，三阶段和终局。与无界面六格的完成快照仅 T1、T2 的终态时间差一物理步。 |

各路线核对三次传输、保护阶段、真实锁线、唯一胜利、释放根、完成档拒写与重试、报告返回及重开。另分别启动两次独立进程，复制战前代次供继续，原完成槽供重开报告。指纹均与相应二进制匹配。测试没有读写玩家进度。

**历史恢复。** 另以无共享对象的克隆分离检出 [P4-H 3c13815ae76378b2b9a3a3bf86a2e2c8c939816d](https://github.com/FreeGiv1ng/NieR-Panda/commit/3c13815ae76378b2b9a3a3bf86a2e2c8c939816d)，对象检查、当版导入、主入口、148 文件校验与 84 项加载通过。按[历史复现步骤](../p6/REPRODUCE.md)用旧版五格路线走 12,856 步，通过 133 项，7,048 字节战前档和 5,412 字节完成档与[当版归档](https://github.com/FreeGiv1ng/NieR-Panda/tree/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/routes/omit-30)解压结果逐字节相同。旧版首导副产物留在副本。

## D　正式性能与偏差

D02，Windows x64、i7-14650HX、32 GB、RTX 5060 Laptop，120 DPI、143.912 Hz。Vulkan Forward+，1920×1080，4×MSAA，VSync 开，默认引擎上限 0，物理 60 Hz。P6-P 同尺寸屏外实窗入口，不设固定帧率、不截图。WASAPI 48 kHz，原创音效与四区环境音实播，音乐零起播，未静音。两轮各 164 项检查通过。统计首个活动绘制至返回软件的 frame_post_draw 单调间隔，含切换、失败和自然终局。FPS 为样本数除以秒数，最近秩分位，不剔除停顿。

| 默认实窗 | 绘制间隔 | 平均 FPS | P95 ms | P99 ms | 最大 ms | 超过 25 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [首次独立配置](timing.json) | 37,572 | 139.30 | 9.458 | 10.337 | 2,435.812 | 13 |
| [沿用缓存复测](repeat.json) | 37,728 | 143.74 | 9.492 | 10.315 | 109.403 | 5 |

[首轮原始间隔](timing.csv.gz)为 269.722 秒，[复测原始间隔](repeat.csv.gz)为 262.472 秒。均无绘制序号缺口，物理回放步数及两份完成档散列一致。有焦点变化。分位数及平均 FPS 均达到 [DEC-136](../../DECISIONS.md#dec-136) 默认组数值要求。窗口回调间隔不代表输入延迟或实际屏幕呈现。

**首轮明显停顿须保留。** T1 首次挂起绘制 2,435.812 ms，T1 清场 1,256.454 ms，R1 重组 1,533.895 ms，R4 战斗 1,192.809 ms，B 第三阶段 1,561.004 ms。最后一处为未挂起、有六颗弹、非 B05。首轮 B05 窗口峰值 69.827 ms。复用缓存后战斗核心最大 14.621 ms，B05 最大 12.567 ms，整线未挂起最大 48.419 ms。只能确认这次复测未重现秒级停顿，不能归因为某个驱动或声称消除。

[P6 历史](../p6/PERFORMANCE.md)附加限 60 修正后平均 59.76 FPS、P95 17.264 ms、P99 17.914 ms，P95 超标 0.594 ms，未达标、用户接受。P6 修正后默认首轮中断、有效复测和 [P6-P](../p6-env/README.md) 的课程试听负载各自保留。此次未重测限帧组，未合并平均。

## 限制与放行

- 直接沿用 [P6 机制和体验矩阵](../p6/MATRIX.md)及 [P6-P 回归](../p6-env/regression.json)。26 例 2,728 项和连续 24 次战前恢复是历史结果。本轮未重复全套，收束时按用户要求停止额外游戏测试。
- R3 局部清格可能误发跨区粒子，原建议 BUG-P2，实际锚点、进度与开门判定不受影响。先存 CP-03 再领 F 会按五格恢复，终局图可能出现内部键 REST.F。见[历史复现](../p6/PLAY_REVIEW.md)。未改动玩法、难度、地图、美术或声音。
- 未覆盖其他显卡、不同物理 DPI、真实断电、长时显存、人工静音辨识和无死亡人工计时。既有 P0～P6 用户结论按原范围使用。未发现新的未处理 BUG-P0/P1。用户在最终验收时已接受长帧等现有性能偏差。
- 用户确认两项验收结论并授权正式发布。具体试玩步骤与复审原文未随本次授权提供。[候选送验记录](https://github.com/FreeGiv1ng/NieR-Panda/blob/1fdddf9779f1d64139f3657700a48d6d9ec084e4/docs/evidence/p7/README.md)保留原试玩建议。

## 复核入口

在 Windows 干净克隆按 [README](../../../README.md) 安装工具。以下回放和计时命令需检出 [v1.0.0 标签](https://github.com/FreeGiv1ng/NieR-Panda/tree/v1.0.0)，当前分支仅保留正式制包工具。以下记录复现方法。分别使用全新输出目录，按需选取步骤。图形窗口使用真实音频，性能驱动在正式采样前把窗口移至屏幕外。仅在有相应图形设备和音频输出的环境运行。

```powershell
python -X utf8 tools/p7/package.py $godot dist/local
$zip = 'dist/local/NieR-Panda-v1.0.0-windows-x64.zip'
python -X utf8 tools/p7/replay.py $godot $zip build/verify prepare five six
python -X utf8 tools/p7/replay.py $godot $zip build/verify window timing repeat
python tools/p6/timing.py docs/evidence/p7/timing.csv.gz
python tools/p6/timing.py docs/evidence/p7/repeat.csv.gz
```

原始目录、完整日志、模拟存档及缓存仅在验收时本机留存，结项维护已清理。公开记录含设备、逐帧间隔、检查名称、摘要和散列。复测时复用首次计时的应用目录，另建设置和试档。复核工具后续补充的警告分类及复测参数不参与游戏导出。
