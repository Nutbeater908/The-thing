# The Thing · V8 R6

R6 包含 M1、T2、双侧挂载、装甲与内构分析、战术竞技场、战区生涯和内容编辑器。新侦察机、烟幕装备、火箭巢与支援炮仍处在外观选型阶段。

## 启动

Windows 用户可以根据用途选择入口。

| 目的 | 从仓库根目录启动 | 实际运行的内容 |
| --- | --- | --- |
| 编辑项目 | [Open-V8-Editor.cmd](../Open-V8-Editor.cmd) | 直接在编辑器中打开 `v8/project/`。 |
| 运行最新源码 | [Run-V8-Source.cmd](../Run-V8-Source.cmd) | 首次运行自动导入，随后从源码进入主菜单。即使已有试玩包也不会启动它。 |
| 使用已有试玩 | [v8/play/](play/) 下的快捷脚本 | 优先运行对应的 R6 试玩包。 |

新入口优先使用环境变量 `GODOT_EXE` 指向的 Godot 4.7.1 可执行文件，其次查找 PATH 中的 `godot.exe` 或 `Godot_v4.7.1-stable_win64.exe`。如有多个版本，请明确设置 `GODOT_EXE`。项目管理器中可用 `tag:v8` 筛选，正式工程有 `main`、`r6` 和 `v8` 标签，工程名称保持不变。

用 **Godot 4.7.1 stable** 导入 [project/project.godot](project/project.godot)。首次导入会生成资源缓存，完成后按 F5 进入主菜单。默认使用 Forward+。若显卡需要兼容模式，可改用下方的 OpenGL 命令。

以下命令在仓库的 `v8` 目录执行，假定 `godot` 指向 Godot 4.7.1。

```sh
godot --headless --path project --import
godot --path project
godot --path project --rendering-method gl_compatibility
```

Windows 也可在首次导入完成后运行 [装配](play/Start-Arena.cmd)、[部署](play/Start-Arena-Deploy.cmd)、[钢厂](play/Start-Arena-Steel.cmd)、[靶场](play/Start-Arena-Range.cmd)、[兼容模式](play/Start-Arena-GL.cmd) 或 [内容编辑](play/Start-Content-Editor.cmd)。快捷脚本优先使用已导出的 R6 程序，其次使用环境变量 `GODOT_EXE` 指向的引擎或 PATH 中的 `godot.exe`。

## 试玩

- **机体装配**　左边选机体，点模型上的部位打开替换菜单，按住 Alt 查看标注。点击候选件即时试装。切换机体保留各自草稿，右下确认整套方案。I 打开整机数据。
- **部署**　F5 到靶场，F8 到部署，部署时用 T 切换白盒与钢厂，Enter 出击。演习和生涯分开管理配装与库存。
- **驾驶**　WASD 移动，鼠标瞄准，C 自由观察，Tab 切换视角。T2 站定时机舱先转，移动时底架跟随镜头朝向。M1 整机转向。
- **交战**　鼠标左右键控制双挂武器，Shift 切换炮镜，镜内滚轮或 F1 切换 4× 和 8×。圆形仪表外圈的琥珀灯表示受损，红灯表示失效，L、R 分别对应左腿、右腿。F10 打开系统菜单。

## 编辑内容

从主菜单进入内容编辑，搜索文字或部件，保存并重启生效。文字中的格式变量须保持数量、类型和顺序。标识、资源引用及部分结构字段只读。从源码或 `play/` 的标准试玩包运行时，修改保存在 `play/content-edits.json`。从 `build/` 的导出包运行时，修改保存在 `build/content-edits.json`。后续覆盖保存前会备份上一份。编辑器里的可调数值与 [部件资源](project/parts/) 相对应。

程序烘焙到贴图中的文字不在文案索引中。更新界面文字时可使用 Node.js 运行 `node tools/index_words.cjs --connect`，检查变更后运行 `node tools/index_words.cjs --check`。仅运行游戏无需 Node.js。

## 导出和验证

安装同版本 Windows 导出模板，在 `v8` 目录执行以下命令。`Drive` 预设将程序和内嵌资源包导出到 `build/`。该目录已随仓库提供，构建产物由 Git 忽略。

```sh
godot --headless --path project --import
godot --headless --path project --export-release Drive
```

上面的命令会重新导入资源，导出包只写入 `build/`，不会替换 `play/` 内的试玩包。验证通过后另行发布。复查导出包时直接运行 `build/TheThing-V8-Arena-R6.exe`，原有试玩快捷脚本不会自动改用它。请注意，导出包的生涯与内容改值跟随程序目录，演习配装仍使用 `user://`。自动测试需在隔离副本中保留 `--audit`。

在独立测试副本完成首次导入后，可用下列命令验证内容表和演习装配。保留 `--audit`，使测试使用隔离配置。

```sh
godot --headless --path project -- --audit --check-content
godot --headless --path project -- --audit --arena-check --r6
```

已知问题包括钢厂场景和压力测试退出时偶发资源释放警告。源码仓库不含导出程序、个人存档、编辑结果、导入缓存或本地美术参考图册。
