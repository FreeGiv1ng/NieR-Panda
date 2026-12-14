# 可选的本地 MCP 开发环境

用 Godot 4.7.2 Standard 打开 `project.godot`，按 F5 从 [`res://scenes/game/campaign.tscn`](../scenes/game/campaign.tscn) 进入正式流程。P3 单房专项的 [`main.tscn`](https://github.com/FreeGiv1ng/NieR-Panda/blob/a25b3206b73eea03e9d03110c133a2f478b443a8/main.tscn) 仅在历史版本中保留。开发时可选用 MCP 让 Codex 访问编辑器或测试游戏，需要时从上游取得对应版本。

## Blender MCP 与 Godot MCP 共存

P2-A-R1 在一次性 Codex App Server 原生会话中同时枚举两套开发工具，完成 Blender 场景读取、材质编辑、导出和停服重连，并复查 Godot 场景。Blender 使用专门的本机隔离会话及短时回环监听；当前桌面聊天没有持久加载此次 Blender 配置。正式操作说明记录了固定依赖、启动、核对监听、重连与收尾步骤。[Blender 工具链操作说明](ART_PIPELINE.md)

## Godot 服务端与编辑器插件

上游仓库为 [OREBRON/godot-mcp](https://github.com/OREBRON/godot-mcp)。本项目的 P0 验收基于[固定提交](https://github.com/OREBRON/godot-mcp/tree/20ca9bd083ad752d81fdcd7913cf217712512597)。该提交的文件树和 README 中尚未找到明确的再分发许可证，公开仓库仅记录安装方法。

1. 在工程以外的目录获取上述完整提交，使用 `git rev-parse HEAD` 确认结果为 `20ca9bd083ad752d81fdcd7913cf217712512597`。
2. 在源码根目录使用满足 `go.mod` 的 Go 工具链。此版本要求 Go 1.27.3，P0 使用 Go 1.27.4 在 Windows x64 上构建。依次执行 `go mod verify`、`go vet ./...`、`go test -short ./...`。设置当前构建进程的 `CGO_ENABLED=0`，用 `go build -mod=readonly -trimpath -o godot-mcp.exe ./cmd/godot-mcp` 编译，将产物放在工程目录之外。
3. 从同一提交复制 `addons/godot_mcp/` 到本地工程的同名目录。在编辑器「项目设置 → 插件」中启用 Godot MCP。已有本地安装应保留其端口补丁。
4. P0 机器上，Windows 排除端口段覆盖了上游的 6510–6529。其本地补丁只将 `plugin.gd` 的 `FIRST_PORT` 从 6510 改为 16510，`PORT_TRIES` 保持 20。使用相同补丁时先确认目标端口段可用。P0 验收的实际监听地址为 `127.0.0.1:16510`。服务端从自动生成的 `.godot/godot_mcp/bridge.json` 读取端口和认证令牌。
5. 在本机项目级 `.codex/config.toml` 的 `[mcp_servers.godot]` 下，将 `command` 指向服务端可执行文件的绝对路径。在 `args` 中按顺序传入 `--project`、工程绝对路径、`--godot` 和 Godot 4.7.2 可执行文件的绝对路径。Codex 使用 stdio。打开主场景后可用 `project_info` 核对编辑器连接，再用 `scene_tree` 读取 `Main` 根节点。

## 本机与公开工程的区别

本机插件、项目级 Codex 配置及运行时桥接文件均由 Git 忽略。启用插件还会在已跟踪的 `project.godot` 中增加编辑器启用项。本机保留该项以维持 MCP 连接，公开版本省略该项，使无插件的编辑器也能直接打开。Godot 4.7.2 的编辑器启动不会从根目录 `override.cfg` 读取这一启用项。

已有本地安装的工作区会显示 `project.godot` 存在未暂存修改。这是可审查的本机差异。以后修改其他工程设置时，用 `git add -p -- project.godot` 仅暂存公共设置，并用 `git show :project.godot` 检查暂存版本。保留本地启用项及补丁，避免用整文件还原或批量暂存把两种配置混在一起。
