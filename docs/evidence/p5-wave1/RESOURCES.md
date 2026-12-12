# PURGE 运行资源及许可

> 以下为 Wave 1 盘点。三首 8-bit 录音的本机课程试听、公开版静默及 D09 结案见 [P5 资源与混音](../p5/ARCHIVE.md#sound)。

| 资源 | 来源与再分发 |
| --- | --- |
| 桌面 `lake.png` | 本批用 ImageGen 生成的原创湖畔、草甸与松林摄影风背景。生成指令要求 16:9、无文字及标识，采用湖面与多层远山构图。运行版采用该生成图，SHA-256 为 `2cede27be33147c10b8211504bc58ebf183650fe102569696aa431f05d1c7937`。 |
| PURGE 徽标与桌面记录图标 | 工程原创 SVG，源图随项目交付。桌面控件、状态反馈、标题栏和任务栏由 Godot 原生组件绘制。 |
| Noto Sans SC Regular | 官方 Sans2.004 未改动 OTF，固定提交 `523d033d6cb47f4a80c58a35753646f5c3608a78`，SHA-256 `faa6c9df652116dde789d351359f3d7e5d2285a2b2a1f04a2d7244df706d5ea9`。Adobe 版权与 OFL 1.1 随字体保存。 [固定版本字体](https://github.com/notofonts/noto-cjk/blob/523d033d6cb47f4a80c58a35753646f5c3608a78/Sans/SubsetOTF/SC/NotoSansSC-Regular.otf) · [对应许可](https://github.com/notofonts/noto-cjk/blob/523d033d6cb47f4a80c58a35753646f5c3608a78/LICENSE) |
| IBM Plex Mono Regular | Google Fonts 上游未改动 TTF，SHA-256 `6a3412f058c7d8dfd9170c41e85ade48e5156ecb89356110ca57a0a27734af46`。IBM 版权与 OFL 1.1 随字体保存。 [字体目录及许可](https://github.com/google/fonts/tree/main/ofl/ibmplexmono) |
| 试档与证据图 | CP-01、CP-02 来自正式场景踏完教学、R1～R3 并实际写入后的测试槽。CP-BOSS 与完成档沿用 P4-H 正式回放的独立测试数据。截图来自本批实际 Godot 前台窗口。 |

本批软件和战斗窗口使用自带字体。中英文混排用 Noto Sans SC，品牌与桌面英文标记用 IBM Plex Mono。发布包须一并带入第三方字体许可证。Wave 1 只建立音量总线与设置，运行资源无商业原声或 Windows 系统资源。

## 三首音乐的只读本机盘点

从独立 AudioLab 的 `local_audio` 读取六个 MP3，Godot 4.7.2 可打开并返回下表时长。Windows 文件属性中六个文件的曲名、专辑和艺人为空。02 normal 报告 128 kbps，其余五个文件报告 192 kbps。文件身份首先来自用户给出的对应关系与 AudioLab 历史说明。原声出版目录、8-bit 编曲者、母带来源与再分发凭证须在 P5-F 核验。

| 策划曲目 | normal 音源及 SHA-256 | reference 8-bit 音源及 SHA-256 |
| --- | --- | --- |
| MUSIC-01 · City Ruins - Rays of Light | 382.990 秒 · `36c80cc93a4190042a7858a8bfcddfa79b9527c384c04015586e72946e4dcb90` | 132.888 秒 · `23cb7ee0b435e0781c684b0826eb3537748bebfac01bd1b9ac2f39e9d10680ef` |
| MUSIC-02 · Wretched Weaponry: Medium/Dynamic | 424.739 秒 · `3d89d3aa3d8a004e96aa31f68c0d8fc109535bc799c8dfc9985cb49fa0a34fb6` | 183.647 秒 · `a5e3b51496a6430311314a65ff8bc86ec3dbdf830495fce7b1cf4fb49e0a8e96` |
| MUSIC-03 · The Sound of the End | 326.565 秒 · `a342e5a334b331bab96bc2572c8afd1596602389ec8dbb7e3b44193fdf390e8d` | 160.241 秒 · `59bc99c157bd6c38ccea748167edff23378f22b6a4a57cd6ffe868cac709785c` |

上表保留 Wave 1 只读盘点。2026-12-08 起 DEC-130 确认对应 8-bit 改编成为正式设计，缺曲保持静默，原声停止作为候补。AudioLab 资料将文件限定在当时的本机技术验证，并明确不允许分发录音、派生素材及含曲录屏，也不提供将文件用于 PURGE 的许可凭据。D09 继续开放。

Square Enix Music 官方目录确认三首原作品及作曲者。其公开指南的适用对象为直播、视频与图片，不能作为将录音用于 PURGE、改编或再分发的许可。[官方原声目录](https://www.jp.square-enix.com/music/sem/page/nier/automata/) · [NieR 系列素材指南](https://www.square-enix-games.com/en_GB/documents/nier-automata-and-nier-replicant-ver-1-22474487139-guidelines-for-livestreaming-and-posting-video-images-of-nier-series-titles)

| ID 与区段 | 作品与计划改编 | 来源与权利主体 | 游戏内使用 | GitHub 再分发 | 构建包再分发 | 接入 |
| --- | --- | --- | --- | --- | --- | --- |
| MUSIC-01 · 软件、初始化、SCAN、系统恢复 | City Ruins - Rays of Light，冈部启一作曲。上表本机 reference 8-bit 为待核候选。 | Square Enix Music 原声目录可追溯。候选编曲者、母带来源、原作品及改编授权链、署名条款未获证明。 | 缺 | 缺 | 缺 | 静默 |
| MUSIC-02 · DATA、PROCESS、CORE ACCESS | Wretched Weaponry: Medium/Dynamic，冈部启一作曲。上表本机 reference 8-bit 为待核候选。 | Square Enix Music 原声目录可追溯。候选编曲者、母带来源、原作品及改编授权链、署名条款未获证明。 | 缺 | 缺 | 缺 | 静默 |
| MUSIC-03 · CORE 三阶段战斗 | The Sound of the End，帆足圭吾作曲。上表本机 reference 8-bit 为待核候选。 | Square Enix Music 原声目录可追溯。候选编曲者、母带来源、原作品及改编授权链、署名条款未获证明。 | 缺 | 缺 | 缺 | 静默 |
