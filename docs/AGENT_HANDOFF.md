# The Thing · V8 R6 工程交接

**当前基线为 Godot 4.7.1 stable 三维工程。** 竞技场已完成首轮整合，装配、靶场、部署和实战可使用同一套演习配装。北河工业区生涯独立管理分队与库存。现阶段重点见[试玩与验收](待办.md)。

接手时先读[协作规则](../AGENTS.md)和[当前策划案](当前策划案.md)，再核对目标分支、工作区与用户最新决定。历史记录中的待办不自动延续。

## 先识别工程

| 检查项 | 对应入口 |
| --- | --- |
| 正式源码 | [v8/project/project.godot](../v8/project/project.godot)，在项目管理器中显示为 `The Thing - Unified Parts 1219 V8` |
| 默认启动 | [launch.tscn](../v8/project/launch.tscn) → [launch.gd](../v8/project/launch.gd) → [主菜单](../v8/project/showcase/career/start.tscn) |
| 图形后端 | 桌面默认 Forward+。需要兼容模式时，按[启动说明](../v8/README.md#启动)显式选择 OpenGL。 |
| 旧版入口 | 根目录 `project.godot` 与根级 `showcase/`、`scenes/`、`scripts/`、`resources/`、`tests/` 等属于早期版本。 |

当前工程的 `res://` 对应 `v8/project/`。根目录的技术预览也有同名子目录，定位文件时先确认资源根目录。

## 从哪里查

| 任务 | 入口 |
| --- | --- |
| 配装与兼容 | [部件目录](../v8/project/parts/catalog.tres) · [机型](../v8/project/parts/machines.tres) · [装配台](../v8/project/showcase/t2/bench.gd) · [演习方案](../v8/project/showcase/t2/trial.gd) |
| 部署与作战 | [纸图部署](../v8/project/showcase/battle/plotting/station.gd) · [竞技场](../v8/project/showcase/arena/arena.gd) · [分队 AI](../v8/project/showcase/arena/squad_pilot.gd) · [T2 回转](../v8/project/showcase/t2/ring_drive.gd) |
| 装甲与火力 | [弹道、内构与命中回放](../v8/project/showcase/combat/) · [防护分析](../v8/project/showcase/inspection/analysis.gd) |
| 生涯 | [会话与存档](../v8/project/showcase/career/session.gd) · [战区](../v8/project/showcase/campaign/) · [出击](../v8/project/showcase/career/sortie.gd) · [回收](../v8/project/showcase/recovery/) · [账本](../v8/project/showcase/career/ledger.gd) |
| 文字与参数 | [内容编辑器](../v8/project/content/) · [编辑说明](../v8/README.md#编辑内容) |

## 隔离验证

1. 从已核对的源码建立独立副本。排除 `.git`、`.godot`、`addons`，只在副本中移除自动加载与编辑器插件配置。使用独立的项目名或测试路径，不复制玩家档案、个人改值和导出程序。
2. 在副本的 `project/` 上一级目录运行下列命令。假定 `godot` 指向 4.7.1 stable。保留 `--audit`，先导入资源，再分别检查内容与装配。

```sh
godot --headless --path project --import
godot --headless --path project -- --audit --check-content
godot --headless --path project -- --audit --arena-check --r6
```

3. 核对退出码、用例汇总与退出警告，写明实际验证范围。整局、压力、生涯及存档重开需要各自的检查。画面与手感单独验收。

## 两个容易误判的地方

- **运行的版本。** Windows [启动脚本](../v8/play/Start-Arena.cmd)优先寻找 `TheThing-V8-Arena-R6.exe`。编辑器的[默认导出路径](../v8/project/export_presets.cfg)文件名仍是 `TheThing-V8-Integrated.exe`。复查源码时直接启动隔离工程。需要生成 R6 包时按[导出命令](../v8/README.md#导出和验证)明确指定文件名。
- **数据位置。** 保护演习的 `user://arena_outfits.cfg`、生涯的 `user://career_v8/records/` 或导出版的 `play/career_v8/records/`，以及 `play/content-edits.json` 和备份。不要把个人覆盖值当成发行默认值。

[文档首页](README.md) · [早期交接与原型档案](archive/README.md)
