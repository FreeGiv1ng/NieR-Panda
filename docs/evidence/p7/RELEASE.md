# NieR:Panda v1.0.0 正式发布与项目结项

**2026-12-14 · [GitHub Release](https://github.com/FreeGiv1ng/NieR-Panda/releases/tag/v1.0.0) · [Windows x64 ZIP](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/NieR-Panda-v1.0.0-windows-x64.zip) · [SHA256SUMS.txt](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/SHA256SUMS.txt)**

## 验收及结项

| 责任方 | 最终结论 |
| --- | --- |
| Codex | [候选技术自测](README.md)已完成。发布阶段只核验交付对象和远程结果，未重新导出或再跑游戏测试。 |
| 用户 | 最终发行验收通过，接受现有性能偏差、已知非阻塞问题及资源许可限制，正式授权发布与结项。 |
| ChatGPT | 对固定候选源码及证据的合并独立复审通过，零新增阻塞项、零必要修订项。 |

后两项按用户本次正式授权补记。原附加限 60 的 P95 17.264 ms 仍未达标，首轮长帧、R3 粒子和未测边界保留。未扩展课程试听许可。沿用静默音乐和 36 项原创音效及环境声，未增加整体开源许可证。依据 [DEC-138～140](../../DECISIONS.md#dec-138)，P0～P7 完成，项目正式结项，不设 P8。

## 发布对象

- 发布前正式 main、候选和本地 HEAD 均为 [1fdddf9779f1d64139f3657700a48d6d9ec084e4](https://github.com/FreeGiv1ng/NieR-Panda/commit/1fdddf9779f1d64139f3657700a48d6d9ec084e4)。创建前无同名标签或 Release。原[发布准备单](https://github.com/FreeGiv1ng/NieR-Panda/blob/1fdddf9779f1d64139f3657700a48d6d9ec084e4/docs/evidence/p7/RELEASE.md)按固定版本留存。
- 附注标签 `v1.0.0` 的对象为 `90a2a289ba744a89ae3808a2cfc8b539fad9f31e`，注释为 `NieR:Panda v1.0.0 | Windows x64 | PURGE`。发布前后远程解引用均为上述已验收提交。后续 main 仅补记文档。
- [制包提交 19bb26b](https://github.com/FreeGiv1ng/NieR-Panda/commit/19bb26b4e4b4cdfeb8a4e3c8437ca1528ae48d2f)与标签目标的运行和打包输入一致。原包 7 个文件与[候选清单](package.json)逐项一致，含原有四份许可与声明。
- [Release 481592865](https://api.github.com/repos/FreeGiv1ng/NieR-Panda/releases/481592865) 已公开，非草稿、非预发布，目标提交与标签相同。只上传以下两项，GitHub 自动生成的源码归档未计入附件。

## 附件回读

发布前核对草稿附件，发布后重新读取正式 Release、下载两个附件并独立计算 SHA-256。下列大小和散列在本地原件、GitHub 附件元数据和回下载文件三处一致。

| 附件 | 附件 ID | 字节 | SHA-256 |
| --- | ---: | ---: | --- |
| [NieR-Panda-v1.0.0-windows-x64.zip](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/NieR-Panda-v1.0.0-windows-x64.zip) | 879525407 | 48,743,747 | `c42cfc70174e7dc6c40d5400ca2382bee27a309c4bc115b7e3adc0e6a93de45c` |
| [SHA256SUMS.txt](https://github.com/FreeGiv1ng/NieR-Panda/releases/download/v1.0.0/SHA256SUMS.txt) | 879525405 | 100 | `e48ba1c8a40f00fdabdc73df77b532b036544ce397c39693427883642f9c3a7d` |

## GitHub Release 正文

2007 年，PURGE 发起一次深度查杀。中央支持突然中断，你要带着 CLEANER 穿过扫描区、数据区和进程区，直面 PANDA CORE。

- 中文单人 3D 弹幕射击，键盘和鼠标操作。四区九个主房，可选容量支线和三阶段终战。
- 射击、闪避和净化共用能量。橙弹可以抵消，紫弹需要躲开。
- 单槽检查点与查杀报告。先完成 R5 东侧支线，再记录北侧的 CP-03，可在重试时保留第六格生命。

### 下载与启动

选择附件 `NieR-Panda-v1.0.0-windows-x64.zip`，完整解压并双击 `NieR-Panda.exe`。保留同目录的 PCK。无需安装编辑器或联网。请使用支持 Vulkan 的 Windows x64 设备。程序未签名。

```text
c42cfc70174e7dc6c40d5400ca2382bee27a309c4bc115b7e3adc0e6a93de45c  NieR-Panda-v1.0.0-windows-x64.zip
```

WASD 移动，鼠标瞄准，左键连续射击，空格闪避，右键净化，E 交互，Esc 暂停或返回。第一次进入请按提示完成教学。

### 注意事项

- 公开版提供项目自制音效和四区环境音，背景音乐静默。引擎和字体声明见包内 notices。
- 已有同名工程的玩家请留意单槽覆盖提示。存档目录为 `%APPDATA%\Godot\app_userdata\NieR-Panda\campaign\checkpoint\`。
- 首次运行可能出现明显停顿，测试中包括终战。额外限 60 的历史测试未达原 P95 门槛。R3 局部净化可能出现跨区粒子，任务进度以 HUD 为准。

[操作和源码构建](https://github.com/FreeGiv1ng/NieR-Panda#readme) · [项目报告](https://github.com/FreeGiv1ng/NieR-Panda/blob/main/docs/PROJECT_REPORT.md)
