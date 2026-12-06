# P3 核心玩法工程移交

本阶段交付 Godot 4.7.2 Windows x64 的运动、战斗、感染与任务、单槽恢复及综合验收试件。F、G 的用户统一试玩与 ChatGPT 分别对两个固定提交的独立复审待执行。正式 P4 敌人、关卡与 Boss 部署须另获授权。[综合试玩与技术矩阵](../p3-g/README.md) · [P4 接入契约](../../GAME_ARCHITECTURE.md)

| 批次 | 工程固定提交 | 验收来源 |
|---|---|---|
| A 空间与会话 | [4ba2b0d0e10300c31fa879be8163696eef6f0621](https://github.com/FreeGiv1ng/NieR-Panda/commit/4ba2b0d0e10300c31fa879be8163696eef6f0621) | 15 项按适用范围复审通过。性能为起始基准，无需专项实玩。[A](../p3-a/) |
| B 移动与瞄准 | [321e1af0229af131fd139bfe54d5dc6c3fb169f4](https://github.com/FreeGiv1ng/NieR-Panda/commit/321e1af0229af131fd139bfe54d5dc6c3fb169f4) | 独立复审与六项实玩通过。特殊工具窗输入和其他 DPI 继续跟踪。[B](../p3-b/) |
| C 实体弹及结算 | [86cc601029abb2166cf10a6046cee35d4aa916b3](https://github.com/FreeGiv1ng/NieR-Panda/commit/86cc601029abb2166cf10a6046cee35d4aa916b3) | 主体复审与五项实玩通过，黑白部位高度进入专项。[C](../p3-c/) |
| C-Final 有限高度 | [d494bc903993b78d9f91f3bceae01b05101338df](https://github.com/FreeGiv1ng/NieR-Panda/commit/d494bc903993b78d9f91f3bceae01b05101338df) | 独立复审通过。DEC-115 确认真正同刻白优先，出生真实重叠照常结算，采用白弹有高度的棱柱与实际黑白网格接触。[C-Final](../p3-c-final/) |
| D 能量、闪避与擦弹 | [c83a55c4a6d33282b7cd5fd4e77f6d8c9e2c3843](https://github.com/FreeGiv1ng/NieR-Panda/commit/c83a55c4a6d33282b7cd5fd4e77f6d8c9e2c3843) | 独立复审与六项实玩通过。DEC-116 的 PF-006 A 清零末速；出生在擦弹区与外缘相切均须安全离开，真正同刻销毁优先。[D](../p3-d/) |
| E 感染、任务与功能 | [e077d3e70fa0105da0dacdc8fa7afca7a4ca6ffd](https://github.com/FreeGiv1ng/NieR-Panda/commit/e077d3e70fa0105da0dacdc8fa7afca7a4ca6ffd) | 独立复审与六项实玩通过。DEC-117 确认 D04 A，同刻先再感染、后净化，再统一判断终态，死亡优先失败。[E 及复审补记](../p3-f/prior.md) |
| F 修复与持久化 | [8f546ecd8a034a93d7516a993cc42b97fce2218a](https://github.com/FreeGiv1ng/NieR-Panda/commit/8f546ecd8a034a93d7516a993cc42b97fce2218a) | H/F、四处检查点、单槽故障与真正跨进程恢复。P3F-01～26 技术检查及具体范围已归档。[F](../p3-f/) |
| G 综合验收 | 本页所在 G 工程提交，唯一父提交为上述 F。运行下方命令显示完整固定对象。 | 描述各自技术、隔离候选与实窗负载的结果，供用户试玩与 ChatGPT 独立复审。[G](../p3-g/) |

```sh
git log -1 --diff-filter=A --format="%H %P" -- docs/evidence/p3-g/README.md
```

## 后续验证责任

| 项目 | 已获得的证据与后续责任 |
|---|---|
| PV-RISK-005 | 综合链含零擦弹起步下的射击、闪避与净化，以及 R5 单弹收益。P4／P6 验实际关卡经济、低血和全程零擦弹路线。 |
| PV-RISK-007 | 冻结 XL 相机、真实 CORE 实体与合法到达的后方画面见 G。P4-G 在实际攻击预警、多实体和玩家集中体验中决定可读性与最终活动空间。 |
| PV-RISK-008/009 | 普通 Win32 焦点、黑边、持键确认与重建已有运行记录。其他设备 DPI、特殊捕获工具窗及发布环境兼容性留 P6。 |
| PV-RISK-010/018 | 已运行有高度的 N04-S 部位与多目标旋转压力；后续复杂弹种、后方绕盾窗口、高压追击及 D06 由 P4-G/P6 实测。 |
| PV-RISK-011 | G 结果分别登记三档负载、真实帧时及有限会话释放。完整游戏 D02 与长期资源回收仍属 P6-C。 |
| PV-RISK-012/013 | P3-F 实测跨房方格、H/F、门禁、单槽异常、中断与重启，保留过一次目录发布失败。P4-H 测正式回返，P6 测目标部署与持续异常。物理断电未实测。 |
| PV-RISK-019 | R3、R5、容量晶体和必要任务状态在综合会话结算。P4-E/F/H 验实际三批守护攻击、完整连接与正式 F 部署。 |
| D05、守护弹归属 | 节点阻挡 A/B 均可比较，用户倾向 B，最迟 P4-E 实际守护战前裁决。守护弹同时接触玩家及节点的归属独立待决。 |
| D06、D07 | 非玩家弹与 Boss 本体的碰撞语义，以及必要保护核心长期无安全生成位置时的处理由 P4-G 决定。 |
