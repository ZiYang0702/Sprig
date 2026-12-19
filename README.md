# 任务

住在 Mac 菜单栏里的轻量任务看板。按 **Shift + Z** 随时唤出，在项目之间拖动待办，给重点加星，完成后划掉。数据保存在本机，无需账号或网络。

[![下载 Mac 版任务（DMG）](docs/download.svg)](https://github.com/ZiYang0702/Sprig/releases/latest/download/Sprig.dmg)

macOS 14 及以上 · Apple 芯片和 Intel 通用 · [发行说明与校验文件](https://github.com/ZiYang0702/Sprig/releases/latest)

![任务面板示例，展示三个项目、进度、备注和星标](docs/board.png)

## 安装

1. [下载 Sprig.dmg](https://github.com/ZiYang0702/Sprig/releases/latest/download/Sprig.dmg)，双击打开。
2. 将「任务」拖到 Applications 文件夹，然后从「应用程序」里打开。启动后在菜单栏找「任务」。

此版本采用本地临时签名，未经 Apple 公证。如果系统提示无法验证开发者，请先核对下载来源和发布页中的 SHA-256。确认可信后，可按 [Apple 的说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」选择「仍要打开」。

## 记下工作

1. 点「新建项目」，输入名称，按回车。
2. 点列内「添加待办」，写下内容和可选备注。标题框按回车，备注框按 Command + 回车，或点「保存」。
3. 在标题或备注里选中文字，点加粗、下划线或删除线。未选择时，格式应用到当前整个输入框。再次点击可以去掉格式。也可以按 ⌘B、⌘U、⇧⌘X。
4. 点正文修改。点击左侧圆圈完成，再点一次恢复。列头显示完成数和总数。
5. 移到一条待办上可加星或置顶。星标只作标记，置顶将待办移到本项目开头。取消置顶会恢复原来的顺序。
6. 左右滑动查看其他项目。在一列内上下滚动查看该项目的待办。双击项目名称可原地修改，按回车或点别处保存，按 Esc 取消。点列头的进度数字可以编辑或删除项目。

## 控制面板

拖动顶部标题区可移动窗口。拖动边缘或四角可以缩放。首次打开时显示在屏幕右上角，随后记住位置和大小。

- 点击菜单栏「任务」或按 Shift + Z 切换面板。菜单栏空间不足时，先点双箭头展开隐藏的项目。这个组合会占用大写 Z。需要打字时，右键菜单栏「任务」选择「关闭 Shift+Z」。同一菜单可以恢复快捷键或退出程序。
- 点图钉让面板在切换应用时保持可见。点减号收起。编辑时按 Esc 取消本次编辑。
- 面板收起一分钟后释放无编辑框的页面。下次显示时重新加载，并尝试恢复滚动位置。已打开的编辑框留在内存里。退出前保存草稿。

## 排列项目和待办

- 拖动项目标题调整顺序。横排时左右拖，竖排时上下拖。双击标题仍可改名。
- 拖动待办正文可以在项目内排序，也可以移到另一个项目，包括空项目。按插入线的位置松手，或按 Esc 取消。置顶待办始终排在普通待办之前，两组内分别排序。
- 点图钉右侧的排列按钮切换横排和竖排。横排时拉宽窗口即可同时显示四列或更多，空间不足时左右滚动。竖排时所有项目从上到下排列。排列方式和顺序会自动保存。

## 数据与恢复

新版本沿用原有的 Sprig 数据目录。任务保存在 `~/Library/Application Support/Sprig/board.json`，每次修改前留一份上一版 `board.json.bak`。第一笔保存之前没有旧版。没有云同步。删除项目会连同其中的待办一起删除。

如需恢复上一版，先退出应用。用 Finder 的「前往文件夹」打开上述目录。把现有两个文件复制到其他位置留底。将 board.json 移到其他位置，再将 board.json.bak 的副本命名为 board.json。重新打开「任务」核对。长期备份请把该目录纳入 Mac 备份。

## 构建和验证

自行构建需要 macOS、Xcode Command Line Tools、Node 22.18 或更高版本和 npm。验证另需 Python 3、ffmpeg 和图形会话。当前项目使用 Swift AppKit、WKWebView、React 和 StyleX。构建时生成静态资源。正式版不编译验证驱动。

```sh
npm ci --ignore-scripts
npm run check
node tests/marks.mjs
node tests/reorder.mjs
npm run build
npm run package
npm run verify:build
npm test
scripts/check-window
scripts/check-drag
```

`npm run build` 生成本机架构的 `dist/任务.app`。`npm run package` 生成通用安装包 `dist/Sprig.dmg`。

查看 [验证技能](.cursor/skills/verify-sprig/SKILL.md) 与 [功能地图](.cursor/skills/verify-sprig/features/README.md)。验证版由脚本启动，只在临时目录创建示例数据。窗口与拖拽测试会操作系统鼠标，请单独运行。验证证据放在 evidence 下。
