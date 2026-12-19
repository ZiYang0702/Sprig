# 项目列

按项目整理待办，横向查看多列。

## Sub-features

- P1 新建和改名。
- P2 横向滚动和删除。

## How to get to it (user POV)

空看板点中间的「新建项目」，有项目后点右上角的同名按钮。双击列名可直接改名，按回车提交，按 Esc 取消。点进度数字也可打开项目编辑和删除。项目放不下时，用触控板左右滑动。

## Driving it with control

Preconditions: 空看板，已运行 ctl doctor。

- 运行 `ctl click 新建项目 && ctl fill 项目名称 新网站 && ctl click 创建`。出现 新网站 列与 0/0。
- 运行 `ctl dblclick '重命名项目 新网站' && ctl fill 项目名称 新网站2 && ctl key 项目名称 Enter`。新名称出现在列头和 board.json。
- 运行 `for p in A B C; do ctl click 新建项目 && ctl fill 项目名称 "$p" && ctl click 创建; done`。第四列可见。
- 运行 `ctl scroll 项目看板 '-10000,0'` 后运行 `ctl shot left`。运行 `ctl scroll 项目看板 '10000,0'` 后截图右侧。确认首列和末列都能看到，底部没有横向滚动条和翻页按钮。再向左滚回第一列。
- 运行 `ctl click '编辑项目 新网站2' && ctl click 删除项目 && ctl click 确认删除`。检查界面和 JSON 均只余三列。

## Gotchas

删除项目会删除其中所有待办。仅使用临时数据。新建后看板自动滚到新列。
