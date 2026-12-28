# 任务

住在 Mac 菜单栏里的轻量任务看板。按 **Shift + Z** 随时唤出，在项目之间拖动待办，给重点加星，完成后打勾。未完成的待办始终在上方，已完成的按日期从新到旧排列。任务数据保存在本机，离线也能使用。

[完成日期与排序](docs/completion-order.md)从 1.3 开始支持。下方按钮下载最新正式版。

[![下载 Mac 版任务（DMG）](docs/download.svg)](https://github.com/ZiYang0702/Sprig/releases/latest/download/Sprig.dmg)

macOS 14 及以上 · Apple 芯片和 Intel 通用 · [发行说明与校验文件](https://github.com/ZiYang0702/Sprig/releases/latest)

![任务面板示例，展示未完成待办和右对齐的完成日期](docs/board.png)

## 安装

1. [下载 Sprig.dmg](https://github.com/ZiYang0702/Sprig/releases/latest/download/Sprig.dmg)，双击打开。
2. 将「任务」拖到 Applications 文件夹，然后从「应用程序」里打开。启动后在菜单栏找头顶小鸭的猫咪图标。图标背景透明，颜色随菜单栏明暗自动切换。

此版本采用本地临时签名，未经 Apple 公证。如果系统提示无法验证开发者，请先核对下载来源和发布页中的 SHA-256。确认可信后，可按 [Apple 的说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」选择「仍要打开」。

## 自动更新

**从 1.1 升级**需要手动下载安装一次。先退出旧版，再将新版拖进「应用程序」并选择替换。原有项目、任务和设置都会保留。

从 1.2 开始，应用默认每四小时通过 GitHub Releases 检查更新。新版会在后台下载，经过签名校验后，等面板连续收起 30 秒且没有正在编辑的内容时自动安装。更新后应用会在后台重新启动。若一直在编辑，下次退出时也可完成安装。需要系统授权时，按 macOS 提示操作。

右键菜单栏的猫咪图标可选择「检查更新…」，也可以取消勾选「自动更新」。更新检查无需上传任务内容。

## 记下工作

1. 点「新建项目」，输入名称，按回车。
2. 点项目顶部、进度数字旁的「＋」，写下内容和可选备注。滚动长列表时，入口仍在当前项目顶部。标题框按回车，备注框按 Command + 回车，或点「保存」。
3. 在标题或备注里选中文字，点加粗、下划线或删除线。未选择时，格式应用到当前整个输入框。再次点击可以去掉格式。也可以按 ⌘B、⌘U、⇧⌘X。
4. 新待办出现在未完成区的置顶项下方。点击正文修改。点击左侧圆圈完成，右侧用浅灰色显示完成日期，例如 `12/21`。标题保留原有格式。再点一次恢复，日期消失。
5. 移到一条待办上可加星或置顶。星标只作标记，置顶将待办移到未完成区或同一完成日的开头。取消置顶会恢复原来的顺序。
6. 左右滑动查看其他项目。在一列内上下滚动查看该项目的待办。双击项目名称可原地修改，按回车或点别处保存，按 Esc 取消。点列头的进度数字可以编辑或删除项目。

## 跟进与回顾

- 新增或编辑待办时，点日历图标，选「明天」或指定将来的日期。保存后，事项移到「等待跟进」。到期当天自动回到待办区。想提前处理，打开该事项，点「提前恢复」并保存。也可以直接勾选完成。跟进日期只调整看板分区。
- 今天完成的事项默认展开，往日和「未记录日期」默认收起。点击日期切换展开状态。点顶部「回顾」，选择今日或本周，按项目查看已完成、当前待办和等待跟进。工作周从周一开始。「复制回顾」只带标题和分组，备注留在看板里。
- 在「回顾」下方设置工作时区，默认跟随系统。换时区只影响日期判断，保留已有完成日。回顾根据当前看板生成，已删除和已恢复的记录不会计为完成。
- 脚本或本地 AI 客户端可使用[批量命令](docs/cli.md)查询、预览、确认或撤销操作。只想梳理时调用 `list` 或 `preview`，确认后再调用 `apply`。无需关闭应用，编辑期间请先保存或取消草稿。安装的版本需包含此功能。

在示例看板里查看[长列表底部的新增入口](docs/tasks-bottom-vertical.png)、[等待跟进和完成分组](docs/tasks-grouped.png)或[本周回顾和工作时区](docs/tasks-weekly.png)。

## 控制面板

拖动顶部标题区可移动窗口。拖动边缘或四角可以缩放。首次打开时显示在屏幕右上角，随后记住位置和大小。

- 点击菜单栏的猫咪图标或按 Shift + Z 切换面板。菜单栏空间不足时，先点双箭头展开隐藏的项目。这个组合会占用大写 Z。需要打字时，右键菜单栏的猫咪图标选择「关闭 Shift+Z」。同一菜单可以恢复快捷键或退出程序。
- 点图钉让面板在切换应用时保持可见。点减号收起。编辑时按 Esc 取消本次编辑。
- 面板收起后保留已加载的看板和编辑状态。退出前请保存草稿。

## 排列项目和待办

- 拖动项目标题调整顺序。横排时左右拖，竖排时上下拖。双击标题仍可改名。
- 拖动待办正文可以在项目内排序，也可以移到另一个项目，包括空项目。按插入线的位置松手，或按 Esc 取消。同一项目内可在相同状态、相同完成日和相同置顶状态的待办之间排序。跨项目拖动时保留完成日期。
- 点图钉右侧的排列按钮切换横排和竖排。横排时拉宽窗口即可同时显示四列或更多，空间不足时左右滚动。竖排时所有项目从上到下排列。排列方式和顺序会自动保存。

## 数据与恢复

新版本沿用原有的 Sprig 数据目录。任务保存在 `~/Library/Application Support/Sprig/board.json`，每次修改前留一份上一版 `board.json.bak`。第一笔保存之前没有旧版。没有云同步。删除项目会连同其中的待办一起删除。

如需恢复上一版，先退出应用。用 Finder 的「前往文件夹」打开上述目录。把现有两个文件复制到其他位置留底。将 board.json 移到其他位置，再将 board.json.bak 的副本命名为 board.json。重新打开「任务」核对。长期备份请把该目录纳入 Mac 备份。

## 构建和验证

自行构建需要 macOS、Xcode Command Line Tools、Node 22.18 或更高版本和 npm。验证另需 Python 3、ffmpeg 和图形会话。当前项目使用 Swift AppKit、WKWebView、React 和 StyleX。构建时生成静态资源。正式版不编译验证驱动。

```sh
npm ci --ignore-scripts
npm run check
node --test tests/*.mjs
sh tests/board-commands.sh
npm run build
npm run package
npm run verify:build
npm test
python3 scripts/check-batch.py
python3 scripts/check-layout.py
scripts/check-window
scripts/check-rendering
scripts/check-drag
scripts/check-update
```

`npm run build` 生成本机架构的 `dist/任务.app`。`npm run package` 生成通用安装包 `dist/Sprig.dmg`。首次正式构建会下载并校验 [Sparkle](https://sparkle-project.org/) 框架。验证版不连接更新服务。`scripts/check-update` 使用独立应用标识、临时签名密钥和本机服务器测试完整升级。

有仓库写权限的维护者可以从 [Actions → 发布任务](https://github.com/ZiYang0702/Sprig/actions/workflows/release.yml) 试跑签名或正式发版。准备版本号和发行说明的方法见[发布步骤](docs/release.md)。

查看 [验证技能](.cursor/skills/verify-sprig/SKILL.md) 与 [功能地图](.cursor/skills/verify-sprig/features/README.md)。验证版由脚本启动，只在临时目录创建示例数据。窗口与拖拽测试会操作系统鼠标，请单独运行。截帧检查需要 macOS 屏幕录制权限。验证证据放在 evidence 下。
