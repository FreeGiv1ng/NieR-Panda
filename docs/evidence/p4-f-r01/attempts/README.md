# 修订过程中的实测差异

- 首轮 low 与 capacity 完成了关卡驾驶，但继承的旧采样器读取当时缺少的 `guard_expanded` 属性，导致守护开始与结束两条观测出错。恢复兼容字段后重跑，正式路线逐条检查引擎日志。[首次双路线比较](first/comparison.json)
- node_retry 首次沿用旧版不反击的驾驶。新第一波追击者先击杀玩家，旧试件期望的节点毁坏未发生，停在 R5。新的驾驶保留攻节点射手并实际击杀其他敌人，取得节点失败、重试与成功后 R6 实录。[真实失败](node-before/engine.log) · [修后全程](../routes/node_retry-30/results.json)
- 旧 P4-F low 原样重跑，R5 已三波清场成功，旧“守满 30 秒”断言及整线断言失败，55/57。旧 capacity 在 REST 无法领到 F，36/38。早停后未经过的关卡仅由新版正式驾驶覆盖。[旧版驾驶实录](../prior-routes/checks.json)
- 定向波次及空间脚本首次解析错误均保留，实读旧档的 HUD 同样保留修前观测。[波次](../waves/attempts/first-parse.log) · [空间](../space/attempt-01-space-parse.log) · [HUD 修前](../space/hud-before.json)
