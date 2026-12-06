# P2-F.6 证据索引

2026-12-06，Codex 从首轮、R1 和人工验收准备包逐件读取并验证成员数、成员 SHA-256 和 ZIP 完整性。以下三份是冻结快照。最终状态见[人工验收结果](USER_REVIEW.md)、[最终矩阵](RVT.md)与[正式归档](ARCHIVE.md)。

| 本地文件（仓根相对路径） | 成员 | ZIP SHA-256 | 对应材料 |
| --- | ---: | --- | --- |
| `build/P2-F-first-look.zip` | 247 | `7dbc7f525cc9e09b0237644800d2086cb939ae396bf1b6b57b0e6cbefce8a0ae` | ChatGPT 已独立读取的首轮原包。[成员散列](manifest.json) |
| `build/P2-F-R1.zip` | 106 | `5fea825d05d35b9eead88525de6bdc45968c5741051d91cbd81c6ef90af310b5` | 含完整首轮原包、R1 新增材料、当时更新的文档及实测版采集器。[成员散列](r1/manifest.json) |
| `build/P2-F-user-review.zip` | 366 | `0cc58187c20aacaf9742398a9ea7c5ca72bac5900c65b6ace6bce6fe24b63477` | 人工实看前的准备快照。所附清单按包内原字节提取。[成员散列](USER_REVIEW_MANIFEST.json) |

包内清单标识的是制作当时的字节。R1 报告保留专项交付时的阻塞结论。准备包的验收表、风险记录及矩阵当时尚未经 ChatGPT 独立复审。后续人工结论和 DEC-114 的适用范围由最终固定提交承载。[R1 原报告](r1/REPORT.md) · [DEC-114](../../DECISIONS.md#dec-114)

## 可从固定提交读取的原件

| 范围 | 复审入口 |
| --- | --- |
| F.1 参考与超额弹幕、Boss 锁线 | [四段原速影片、同刻像素对照与试件](visual/README.md) · [逐帧轨迹](visual/samples.json) · [差分与媒体检测](visual/diagnostics.json) |
| F.2 R6 完整／削减、功能与多事件 | [两段原速影片与同一时刻对照](events/REVIEW.md) · [事件记录](events/events.json) · [裁片与解码结果](events/media.json) |
| F.3 首轮试次、异常与资源回收 | [口径、排除及共载说明](PERFORMANCE.md) · [39 个采用试次的 source_csv](performance.json) · [切档异常原段](performance/) · [正式重采](performance/formal/) · [补测](performance/anchors/) · [VSync 对照](performance/vsync/) · [限定回收](recovery/recovery.json) |
| F.3-R1 18 个正式试次 | [各轮 CSV、配置读回及试次身份](r1/raw/) · [含各轮 CSV 链接的数表](r1/RESULTS.md) · [试件及探针身份](r1/run.json) · [宿主计时与后台](r1/HOST.md) · [呈现探针预检失败记录](r1/attempts/preflight01/) |
| F.4 焦点、物理输入与 F.5 试听 | [首次最小化失败](input/minimize-attempt.json) · [自动化输入结果](input/results.json) · [原生窗口启动](input/manual-startup.json) · [四路启动原日志](windows/) · [单轨技术原件](audio/results.json) · [解码失败隔离负例](audio/review-controls.json) · [用户逐项结论](USER_REVIEW.md) |
| 前序继承与回归 | [206 项 Git blob](inheritance.json) · [38 项实际检测及所用版本](regression.json) · [本轮核对数与仓外日志散列](F6_EVIDENCE.json) |

三个快照中的既有非 Markdown 性能、媒体、图像、输入、音频及回归证据分别与本地正式归档原件逐字节比对。公开证据包含 77 份 CSV、六段正式影片及对应配置和检测报告。六段影片累计 1,023 帧、17.05 秒的解码结果由首轮 ChatGPT 复核记录支持。

## F.6 实际复核

- 从开工固定提交、E.5 和 E.6 读取 206 个运行文件的 Git blob 列表，三者完全一致。实际执行 38 项回归的隔离工程里，206 个对应文件的 SHA-256 也与开工导出原字节逐项相同。工作区已跟踪运行文件中只有既有的本机 `project.godot` 配置差异，归档工程继承开工配置。
- 回读这 38 项历史测试记录、原控制台及引擎日志，并比对 15 份专项 JSON 与已登记散列。29 项 Vulkan、9 项 headless 均为退出码 0。F.6 执行的是文件与记录核对。R1 的 17 件场景和资源与运行清单一致。F.1/F.2 及人工输入、音频场景和入口脚本与准备包一致。[原回归逐项结果](regression.json) · [R1 试件散列](r1/run.json)
- 从首轮 39 个 `source_csv` 读出 875,692 个间隔，逐轮核对样本数、时长、平均 FPS、P50/P95/P99 及严格超阈值次数。R1 从相邻时间戳求整数微秒差，逐帧核对 CSV 的间隔列，按频数累计核对 18 轮与 6 个合并组的最近秩、极值、总时长、平均 FPS 和超阈值计数。18 轮共 346,120 个间隔，超过 25,000 µs 为零。参考档限 60、VSync 关／开各为 60.002392／60.002411 FPS，P95 各为 16.688／16.686 ms。重新生成 `summary.json`、`RESULTS.md`、`host-summary.json`、`HOST.md`，四份与 R1 原报告逐字节一致。[机读帧时间](r1/summary.json) · [机读宿主结果](r1/host-summary.json)
- R1 采集时使用的 `r1_run.py` 存于 R1 原包，SHA-256 为 `6823e9f907cc0bf26bdddac1e214ad44bca501bf4b466cf4d2ac064f77428a3c`。固定提交为公开使用调整此工具的本机程序路径定位。已采帧的时间戳、运行配置与采集器身份以原记录为准。[采集器身份](r1/run.json) · [公开工具](../../../tools/p2_f/r1_run.py)

## 仓外原件与最小转交材料

F.1 的 `build/f1-visual/raw/` 保留 783 张逐帧 JPEG。F.2 的 `build/f2-z4_hzemd/raw/` 保留 240 张逐帧 JPEG、89 张 PNG 和一份 JSON。共 1,113 件、305,712,866 字节，每件的相对路径、字节数与 SHA-256 可查。38 项的原控制台、引擎日志及专项输出和菜单启动总路线的相对路径、SHA-256 另列于核对清单。项目副本、软件安装、缓存、包含本机路径的控制台总输出及采集临时目录均留在本机。[原始画面清单](LOCAL_VISUAL_FILES.tsv) · [日志与包清单](F6_EVIDENCE.json)

如复审端无法批量读取 GitHub 的大 CSV，可转交 `build/P2-F-F6-R1-raw.zip`，共 36 件、5,379,338 字节，SHA-256 为 `da5ca7f92be942a975ae7d2fe805c6888e39f363e9512db1aad8c880a9f2c636`。包内只有 18 份原始 CSV 与逐试次对应的 18 份原始元数据 JSON。每对文件的散列见 `trials[].csv_sha256`、`metadata_sha256`。用固定提交的复算脚本和这 36 件输入即可重建帧时间数表。宿主和后台证据另从固定提交读取。[逐试次散列](r1/summary.json) · [复算脚本](../../../tools/p2_f/r1_report.py)

```powershell
python tools/p2_f/r1_report.py --raw docs/evidence/p2-f/r1/raw --out build/f6-r1-recheck
python tools/p2_f/r1_host_report.py --out build/f6-r1-recheck
```
