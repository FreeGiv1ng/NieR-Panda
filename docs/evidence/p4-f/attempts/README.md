# 完整路线的试跑记录

首轮六个 30 Hz 进程在执行前遇到相同的 GDScript 类型推断错误。将三处弱引用明确声明为 WeakRef 后进入正式场景。[各进程退出与日志](01-parse/comparison.json)

第二轮六个进程到达 REST，在 CP-02 打开了正确窗口。测试读取正文来找当前点号，而窗口把当前点号放在标题，正文列旧档、当前与预计 HP。按实际 UI 分别读取标题和正文后通过。保留六份失败结果、完整原轨迹及退出码。[第二轮记录](02-caption/comparison.json) · [通过的完整双率](../routes/comparison.json)

R6 驾驶、空间专项及存储专项的首轮观察分别随专题保存。[R6](../r6/README.md) · [空间](../space/README.md) · [存储](../storage/README.md)
