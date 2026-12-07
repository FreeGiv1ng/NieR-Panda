# P3-F/G 恢复历史专项

以本批运行输入在隔离目录执行原 P3-F 的 `chain_checks.gd`、`flow_edges.gd` 与 P3-G 的 `integration.gd`。物理 60 Hz，30 / 144 Hz 每档分别通过 139、95、55 项断言。六份完整原始轨迹逐字节对照固定 R01 提交 `03357b357deb09acadb6f3273150b025becf6c29` 的同档位文件，六份相同。物理步分别为 4713、6355、3208。[独立解压散列](baseline.json) · [事务和胜利链](chain/comparison.json) · [边界](edges/comparison.json) · [综合恢复](integration/comparison.json)

同一运行输入另通过旧格式检查 38 项、历史 P3 奖励检查 29 项。历史试件沿用原位置和隔离裁决入口，正式 CP-BOSS 及 B 结算另由实际三阶段路线复验。[格式断言](schema_checks.log) · [逐项奖励断言](reward_checks.log) · [CP-BOSS](../checkpoint/README.md) · [终局存档](../completion/README.md)
