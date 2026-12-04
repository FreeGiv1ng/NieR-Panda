# P2-A 字体候选与音频准备

2026-12-05。依据 DEC-088、[UI 与音频专册](../../UI_AUDIO_DESIGN.md)的 VIS-UI-07、UAV-02 及现行单轨要求。本轮读取官方字体文件的元数据和 Unicode 字形映射，未安装字体或将字体加入工程。

## 字体样本

| 候选用途与实际文件 | 固定来源 | 字节数 | 文件 SHA-256 |
| --- | --- | ---: | --- |
| 中文无衬线，Noto Sans SC Regular，静态 OTF | [Sans2.004 对应字体文件](https://github.com/notofonts/noto-cjk/blob/523d033d6cb47f4a80c58a35753646f5c3608a78/Sans/SubsetOTF/SC/NotoSansSC-Regular.otf) | 8,331,336 | `faa6c9df652116dde789d351359f3d7e5d2285a2b2a1f04a2d7244df706d5ea9` |
| 英文等宽，JetBrains Mono Regular，静态 TTF | [v2.304 对应字体文件](https://github.com/JetBrains/JetBrainsMono/blob/cd5227bd1f61dff3bbd6c814ceaf7ffd95e947d9/fonts/ttf/JetBrainsMono-Regular.ttf) | 273,900 | `a0bf60ef0f83c5ed4d7a75d45838548b1f6873372dfac88f71804491898d138f` |

通过 `git ls-remote` 核对标签，再用 GitHub Git Trees / Blobs API 读取标签提交下的实际文件，在内存中解码二进制并计算 SHA-256。两文件的 Git blob 分别为 `fc0fda9394367c16c1af7555a2ae4d5e2e6a6f02`、`dff66cc50702c75abd025dcf49f62a4dcc2d72de`。OpenType 的 name 表中家族与版本分别为 Noto Sans SC 2.004、JetBrains Mono 2.304。

**字符覆盖。** 以正式基线的 `docs/UI_AUDIO_DESIGN.md` 全文作为文案样本，按 Unicode 码点去重并去空白，得到 881 个字符。另测可打印 ASCII 的 95 个码点（U+0020～U+007E）。读取两个字体的 Unicode cmap 格式 4/12，检查每个码点能否映射到非零字形。Noto 覆盖 881/881 和 95/95。JetBrains 覆盖 95/95，且有“→”“±”，缺少“汉”、中文引号及多种全角标点。混排时英文与数值可用 JetBrains，中文应选 Noto。此次检查只确定存在字形，最终文案、字重、回退顺序及 1080p 下的读感留至正式 UI 测试。

复验可按上表 SHA-256 锁定下载件，使用支持 OpenType 的读取器查询最佳 Unicode cmap。对 `set(专册全文)` 中所有非空白字符及可打印 ASCII 求缺集。此次 Windows 工作树专册的字节 SHA-256 为 `612653a8f2a7d55ecc2a58f518e91f8cea8f3fdc4a1eb5a5952936012f6301b5`，换行转换可影响字节哈希。

## 字体再分发

两个固定版本均为 SIL Open Font License 1.1，可随软件嵌入和再分发。实际分发须随每份字体保留完整 OFL 及其版权声明，并使接收者可读。字体本身不能单独销售，字体及其衍生份继续适用 OFL；若裁字、改造或转换格式，应复核保留字体名条款，避免以作者名义推广修改版。原文件版权信息分别为 `© 2014-2021 Adobe (http://www.adobe.com/).` 和 `Copyright 2020 The JetBrains Mono Project Authors (https://github.com/JetBrains/JetBrainsMono)`。本次候选均取未修改的官方文件。[Noto 固定版本许可](https://github.com/notofonts/noto-cjk/blob/523d033d6cb47f4a80c58a35753646f5c3608a78/LICENSE) · [JetBrains 固定版本许可](https://github.com/JetBrains/JetBrainsMono/blob/cd5227bd1f61dff3bbd6c814ceaf7ffd95e947d9/OFL.txt) · [OFL 官方条款](https://openfontlicense.org/open-font-license-official-text/)

## 音频

| 用途 | 已冻结的格式参考 | 后续测试来源与依据 |
| --- | --- | --- |
| 制作母带 | PCM WAV，48 kHz、24-bit | 保留原创无采样素材的生成脚本、作者、生成参数和原始文件哈希，保留合法外部音源的原始格式。 |
| 高频短音效 | PCM WAV，48 kHz、16-bit | P2-F 可用项目原创短脉冲或提示音，记录来源与权利。 |
| 长环境音与音乐 | Ogg Vorbis，必要时回退 PCM WAV | P2-F 可用原创且无第三方旋律的可循环音段验证单轨播放、循环、Esc 暂停恢复、加载错误与静默回退。 |

本轮只核对格式及合法测试资源路线，播放等运行项待 P2-F。正式音乐按 MUS-18～22、D09 逐曲核对录音身份、使用及再分发依据，保存对应的权利凭据与文件哈希。原创技术测试音段的验收不能覆盖三首正式音乐的许可或试听。未调用 ToneFilterVST，未取得或转换原作音频。
