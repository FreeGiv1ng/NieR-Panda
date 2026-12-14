# v1.0.0 发布准备单

**未发布，未创建标签。** 仅在用户对本次 ZIP 完成最终发行验收，并且 ChatGPT 复审通过同一固定候选后执行。保持 [DEC-139](../../DECISIONS.md#dec-139) 的公开边界。

1. 核对 `FreeGiv1ng/NieR-Panda` 正式 main、候选完整 SHA、两项验收和下列散列。检查候选后的差异、仓库和远程标签状态。若发布对象变化，重新核实受影响的证据。
2. 拟创建附注标签 `v1.0.0`，指向通过复审的完整提交，不按浮动分支取值。附注为 `NieR:Panda v1.0.0 | Windows x64 | PURGE`。不覆盖同名标签。
3. GitHub Release 标题用下方标题。只附原验收 ZIP（48,743,747 字节）与 `SHA256SUMS.txt`。本地发布清单中保存固定 SHA。排除构建日志、测试包、私有资源和存档。发布后回读标签目标、附件及校验值，补记正式结项。

---

# NieR:Panda v1.0.0 · Windows x64

2007 年，PURGE 发起一次深度查杀。中央支持突然中断，你要带着 CLEANER 穿过扫描区、数据区和进程区，直面 PANDA CORE。

- 中文单人 3D 弹幕射击，键盘和鼠标操作。四区九个主房，可选容量支线和三阶段终战。
- 射击、闪避和净化共用能量。橙弹可以抵消，紫弹需要躲开。
- 单槽检查点与查杀报告。先完成 R5 东侧支线，再记录北侧的 CP-03，可在重试时保留第六格生命。

## 下载与启动

选择附件 `NieR-Panda-v1.0.0-windows-x64.zip`，完整解压并双击 `NieR-Panda.exe`。保留同目录的 PCK。无需安装编辑器或联网。请使用支持 Vulkan 的 Windows x64 设备。程序未签名。

```text
c42cfc70174e7dc6c40d5400ca2382bee27a309c4bc115b7e3adc0e6a93de45c  NieR-Panda-v1.0.0-windows-x64.zip
```

WASD 移动，鼠标瞄准，左键连续射击，空格闪避，右键净化，E 交互，Esc 暂停或返回。第一次进入请按提示完成教学。

## 注意事项

- 公开版提供项目自制音效和四区环境音，背景音乐静默。引擎和字体声明见包内 notices。
- 已有同名工程的玩家请留意单槽覆盖提示。存档目录为 `%APPDATA%\Godot\app_userdata\NieR-Panda\campaign\checkpoint\`。
- 首次运行可能出现明显停顿，测试中包括终战。额外限 60 的历史测试未达原 P95 门槛。R3 局部净化可能出现跨区粒子，任务进度以 HUD 为准。

[操作和源码构建](https://github.com/FreeGiv1ng/NieR-Panda#readme) · [项目报告](https://github.com/FreeGiv1ng/NieR-Panda/blob/main/docs/PROJECT_REPORT.md)
