# P3 核心玩法工程移交

本阶段交付 Godot 4.7.2 Windows x64 的运动、战斗、感染与任务、单槽恢复及综合验收试件。F/G 主体技术复审、用户七项集中试玩及 FG-Final 固定提交独立复审均已通过，P3 正式验收完成。性能、后方遮挡及偶发发布失败的限定条件继续移交。P4-A 已获本批实施授权。[复审及用户裁决](../p3-final/review.md) · [最终修订与实测](../p3-final/README.md) · [P4 接入契约](../../GAME_ARCHITECTURE.md#p3-g-移交给-p4-的接口)

| 批次 | 工程固定提交 | 验收来源 |
|---|---|---|
| A 空间与会话 | [4ba2b0d0e10300c31fa879be8163696eef6f0621](https://github.com/FreeGiv1ng/NieR-Panda/commit/4ba2b0d0e10300c31fa879be8163696eef6f0621) | 15 项按适用范围复审通过。性能为起始基准，无需专项实玩。[A](../p3-a/) |
| B 移动与瞄准 | [321e1af0229af131fd139bfe54d5dc6c3fb169f4](https://github.com/FreeGiv1ng/NieR-Panda/commit/321e1af0229af131fd139bfe54d5dc6c3fb169f4) | 独立复审与六项实玩通过。特殊工具窗输入和其他 DPI 继续跟踪。[B](../p3-b/) |
| C 实体弹及结算 | [86cc601029abb2166cf10a6046cee35d4aa916b3](https://github.com/FreeGiv1ng/NieR-Panda/commit/86cc601029abb2166cf10a6046cee35d4aa916b3) | 主体复审与五项实玩通过，黑白部位高度进入专项。[C](../p3-c/) |
| C-Final 有限高度 | [d494bc903993b78d9f91f3bceae01b05101338df](https://github.com/FreeGiv1ng/NieR-Panda/commit/d494bc903993b78d9f91f3bceae01b05101338df) | 独立复审通过。DEC-115 确认真正同刻白优先，出生真实重叠照常结算，采用白弹有高度的棱柱与实际黑白网格接触。[C-Final](../p3-c-final/) |
| D 能量、闪避与擦弹 | [c83a55c4a6d33282b7cd5fd4e77f6d8c9e2c3843](https://github.com/FreeGiv1ng/NieR-Panda/commit/c83a55c4a6d33282b7cd5fd4e77f6d8c9e2c3843) | 独立复审与六项实玩通过。DEC-116 的 PF-006 A 清零末速；出生在擦弹区与外缘相切均须安全离开，真正同刻销毁优先。[D](../p3-d/) |
| E 感染、任务与功能 | [e077d3e70fa0105da0dacdc8fa7afca7a4ca6ffd](https://github.com/FreeGiv1ng/NieR-Panda/commit/e077d3e70fa0105da0dacdc8fa7afca7a4ca6ffd) | 独立复审与六项实玩通过。DEC-117 确认 D04 A，同刻先再感染、后净化，再统一判断终态，死亡优先失败。[E 及复审补记](../p3-f/prior.md) |
| F 修复与持久化 | [8f546ecd8a034a93d7516a993cc42b97fce2218a](https://github.com/FreeGiv1ng/NieR-Panda/commit/8f546ecd8a034a93d7516a993cc42b97fce2218a) | 主体技术复审通过，保留必要补充修订 F-R01。四处检查点、单槽故障与跨进程恢复逐项有证。[F](../p3-f/) · [独立核验](../p3-final/review.md) |
| G 综合验收 | [c7cb3cda34f13ef5b00180cd0f81d6f413374521](https://github.com/FreeGiv1ng/NieR-Panda/commit/c7cb3cda34f13ef5b00180cd0f81d6f413374521) | 综合玩法主体技术复审通过。用户七项集中试玩通过，接受 CORE 实施起点和限定性能移交。限 60 P95 超标。[G](../p3-g/) · [验收来源](../p3-final/review.md) |
| FG-Final 收束 | 固定提交 `220674ba51c773b30781164c752be778a74ea6dd`，唯一父提交为 G。 | CP-03 真实发布失败诊断与同节点再确认、成功检查点的资源流水、必要回归及阶段归档。ChatGPT 最终独立复审通过。[最终证据](../p3-final/README.md) |

```sh
git log -1 --diff-filter=A --format="%H %P" -- docs/evidence/p3-final/README.md
```

## 后续验证责任

| 项目 | 已获得的证据与后续责任 |
|---|---|
| PV-RISK-005 | 综合链含零擦弹起步下的射击、闪避与净化，以及 R5 单弹收益。P4／P6 验实际关卡经济、低血和全程零擦弹路线。 |
| PV-RISK-007 | 用户通过 CORE 后方操作并接受 1.50 格作为接入起点，背面贴体时玩家可见 0/520、邻近 N 弹可见 500/799。P4-G 在正式预警和实际攻击中验危险可读性与最终活动空间。 |
| PV-RISK-008 | 普通 Win32 焦点、黑边、持键确认与重建已有 125% DPI 实窗记录。其他设备 DPI 和发布环境窗口兼容性留 P6。 |
| PV-RISK-009 | 普通 Alt+Tab 及原生输入有实测。保留特殊工具窗仍捕获输入的历史记录，P6 核对工具注入和物理操作差异。 |
| PV-RISK-010 | P3-C 已检验连续弹道、薄墙及移动靶接触。P4/P6 验实际复杂弹种和多实体碰撞；D06 由 P4-G 裁决。 |
| PV-RISK-011 | 三档限 60 及混合复测的 P95 均超过 16.67 ms。用户接受 P3 限定移交；P6-C 以 D02 原门槛验完整负载与长期回收。83.121 ms、99.348 ms 两次长帧继续保留。 |
| PV-RISK-012 | P3-F 实测跨房感染方格、H/F、门禁及恢复。P4-H 验正式连接与回返后的世界、任务和功能状态。 |
| PV-RISK-013 | 实测单槽异常、中断与重启，FG-Final 增补 CP-03 同节点恢复及诊断。初次目录发布失败根因仍未确定，物理断电未实测。P6 验实际交付环境的异常恢复。 |
| PV-RISK-018 | N04-S 有限高度的黑白部位、多靶旋转实测已归档。P4/P6 验正式追击中的绕盾窗口、弹幕密度及混合高压的实际安全路径。 |
| PV-RISK-019 | R3、R5、容量晶体和必要任务状态在综合会话结算。P4-E/F/H 验实际三批守护攻击、完整连接与正式 F 部署。 |
| D05、守护弹归属 | 节点阻挡 A/B 均可比较，用户倾向 B，最迟 P4-E 实际守护战前裁决。守护弹同时接触玩家及节点的归属独立待决。 |
| D06、D07 | 非玩家弹与 Boss 本体的碰撞语义，以及必要保护核心长期无安全生成位置时的处理由 P4-G 决定。 |
