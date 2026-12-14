# P6-D · 克隆、运行资源与历史恢复

2026-12-13 · [验收报告](ARCHIVE.md) · [复现方法](REPRODUCE.md) · [当前资产清单](assets.json) · [历史资产清单](history-assets.json)

## 克隆与恢复链

| 版本 | 实际操作与结果 |
| --- | --- |
| [8850b6912da536b7b5b6e6a07d806f2f837b8ff2](https://github.com/FreeGiv1ng/NieR-Panda/commit/8850b6912da536b7b5b6e6a07d806f2f837b8ff2) | 从正式 GitHub main 独立完整克隆，7,424 个文件，无现成缓存。校验对象、导入、主入口启动均成功。首次导入产生 157 个图片或表格的导入文件、342 个翻译文件和 10 个 UID，均为未跟踪项。没有运行资产缺失。 |
| [31f47062e958e4407efa50cdf54c4aa31371e1d6](https://github.com/FreeGiv1ng/NieR-Panda/commit/31f47062e958e4407efa50cdf54c4aa31371e1d6) | 在 docs 根声明引擎无需导入文档，补齐十个已有脚本和着色器的 UID。保留原证据与路径。独立克隆后重跑导入、主场景与 empty、data、process、core、report 五个入口，工作区新增或改动为零。通过 FileAccess 直接读取的历史压缩试档仍可用。 |
| [f6a20da0d93b40d4139e794556b28660841f07f6](https://github.com/FreeGiv1ng/NieR-Panda/commit/f6a20da0d93b40d4139e794556b28660841f07f6) | 正式运行候选。由本地完整 Git 库使用 `clone --no-local` 建立独立对象库，排除未跟踪文件、已安装的编辑器桥接、私有设置、缓存及外部录音。见[逐项结果](clone.json)。后续测试与归档提交不改运行输入。 |
| [3c13815ae76378b2b9a3a3bf86a2e2c8c939816d](https://github.com/FreeGiv1ng/NieR-Panda/commit/3c13815ae76378b2b9a3a3bf86a2e2c8c939816d) | 另建完整独立副本，分离检出已验收 P4-H，使用当时的资源、驱动和主场景。148 个运行文件与 Git blob 相符，84 件引擎资源可载入。五格空槽整线走过四区九房，12,856 步、133 项通过。战前档 7,048 字节、完成档 5,412 字节，分别与当时归档解压后完全相同。[散列与路由](history.json) |

运行候选 7,435 个跟踪文件，首次导入前不存在 .godot。一次外层 PowerShell 调用误把单参数 `--import` 展开成字符，导致直接启动未导入的工程，报找不到缓存。终止该次无界面进程，复核仍无缓存、Git 干净，再用完整参数正常导入。对象库检查、导入、主入口和五个练习入口均返回 0，未见错误或警告。首导与运行后仍无 Git 差异。当前 252 个运行文件全部匹配，134 件可加载。另对照 P4-H 清单，56 件冻结输入的 Git blob 全部一致。

历史版首次导入同样生成了当时缺失的辅助文件，未修改历史。逐字节比较使用同版本的历史基准。P5 的正式教学与 P4-H 两个教学房终态时间有细微差异，跨版本不声称快照字节相同。

首轮按常规目录统计为 244 / 130 和 142 / 80。复核时追踪跨目录引用，补入 P2-B 的地面和门着色器、P2-E 的供能脚本和脉冲着色器，另含各版本已跟踪的 UID。两版均对扩充清单重新校验并逐件加载。清单的 `referenced_outside_roots` 列出差集。

在带上述工具的 [9058a0d](https://github.com/FreeGiv1ng/NieR-Panda/commit/9058a0d6b5e1dbe46eb78d5c4de23d04884875c1) 再建独立完整克隆，7,448 个跟踪文件。对象库、导入、主入口、五种练习入口和 252 个运行文件均复核通过。26 例重新执行的断言顺序、内容、通过状态、退出码和错误数均与 [checks.json](checks.json) 一致，执行后工作区干净。[复验记录](verified.json)

## 逐资源依据

| 文件范围 | 来源、约束与核验 |
| --- | --- |
| `assets/models/` 与 `assets/boss/` 的 8 件 GLB，场景包装、材质、特效、投射物、地面和功能节点 | [P2 生产归档](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p2/ARCHIVE.md) 与 [P4-H 冻结清单](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/docs/evidence/p4-h/inputs.json)。保留获准工程资源，模型源工程不入库。P6 的战斗表现修正仅在 BossView，原模型、贴图、着色器和模型脚本未改。 |
| `assets/ui/purge/` 的桌面 PNG、两件 SVG、Noto Sans SC 和 IBM Plex Mono、两份 OFL | [逐文件出处与字体许可](../p5-wave1/RESOURCES.md)。字体和 PNG 逐件对照登记的 SHA-256。两个 OFL 文件保留，两个原创 SVG 通过版本和实际载入核验。 |
| `assets/audio/purge/` 的 36 件 WAV | [原创声音登记](../p5-wave2/RESOURCES.md) 与 [逐件 SHA-256](../p5-wave2/checks/sfx.sha256)。集合和逐件散列一致，16 位、单声道、48 kHz，含四区环境声。音频加载测试只使用正式播放器和既有 P2-F 原创测试音。 |
| MUSIC-01、02、03 | [DEC-130](../../DECISIONS.md#dec-130) 逐曲身份及 [P5 许可边界](../p5/ARCHIVE.md#sound) 沿用。每曲的 8-bit 录音只用于本机已登记课程试听。实窗计时使用正式原创音效和同一个播放器，未启用本机外部音效替换。每曲均须登记游戏用途、非空许可引用、内容散列并成功解码。正式工程内置批准表仍为空，无可用曲目静默。没有原声替补、联网获取或额外曲目。 |

不扩大 [DEC-135](../../DECISIONS.md#dec-135) 的接受范围。运行许可与 Git 历史、构建包再分发分开登记。此处不推断新增权利。没有发布外部音频、私有清单、许可原文、试听录音、用户存档或原始工作目录。P6 没有导出构建或验证安装包。
