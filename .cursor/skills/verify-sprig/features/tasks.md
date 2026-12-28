# 待办和备注

把具体工作放到项目里，随时记录进展。

## Sub-features

- T1 添加、修改、取消、删除。
- T2 独立纵向滚动。
- T3 标题与备注格式、星标和置顶。

## How to get to it (user POV)

点项目顶部进度数字左侧的加号，填写标题和备注。点保存或在标题框按回车。备注框可以按 Command + 回车。点卡片正文可编辑，取消、叉号或 Esc 关闭编辑。

选择标题或备注中的文字后，可点加粗、下划线或删除线。星标和置顶独立切换。取消置顶后，待办回到原来的顺序。

## Driving it with control

Preconditions: 按项目列第一步创建 新网站。

- 运行 `ctl click '添加待办到 新网站' && ctl fill 待办内容 评审 && ctl fill 备注 周三 && ctl click 保存`。卡片显示两行。
- 运行 `ctl click '编辑 评审' && ctl fill 备注 周五 && ctl click 取消`。备注仍为周三。重复并改按 `ctl click 关闭编辑`，结果相同。
- 运行 `ctl click '编辑 评审' && ctl fill 备注 周五 && ctl click 保存`。确认正文、JSON 和重启后画面均为周五。
- 运行 `ctl click '编辑 评审' && ctl select 待办内容 '0,1' && ctl click 加粗 && ctl select 备注 '0,1' && ctl click 下划线 && ctl select 备注 '1,2' && ctl click 删除线 && ctl click 保存`。检查项目卡片和重启后的文字格式。
- 创建「第二项」，检查它在「评审」上方。运行 `ctl click '加星标 评审' && ctl click '置顶 评审'`，确认「评审」移到最前且带星标。取消其中一个状态后检查另一个状态，再确认取消置顶可恢复原顺序。
- 运行 `for n in {1..10}; do ctl click '添加待办到 新网站' && ctl fill 待办内容 "事项$n" && ctl click 保存; done`。截图顶部显示事项10。运行 `ctl scroll '新网站 的待办' '0,1000'` 后重新截图，底部应有评审。
- 运行 `ctl click '编辑 评审' && ctl click 删除待办 && ctl click 确认删除`。评审从列和文件消失。

## Gotchas

标题为空时不能保存。输入法、回车、Esc 与剪贴板需在窗口内用真实键盘另验。滚动前要确保卡片足以超出列高。
