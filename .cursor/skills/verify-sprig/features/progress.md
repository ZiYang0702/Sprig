# 完成与进度

勾选后记录当地日期，标题保持原有格式。取消勾选会清除日期。

## Sub-features

- C1 完成和恢复。
- C2 进度与持久化。

## How to get to it (user POV)

点击待办左侧的圆形勾选框。再次点击带勾控件恢复。列头显示已完成数和总数。

## Driving it with control

Preconditions: 新网站 只有一张未完成的「评审」卡片，见待办和备注第一步。

- 运行 `ctl shot pending && ctl click '完成 评审' && ctl shot done`。核对勾号和右侧日期。日期采用月/日格式，例如 12/21，与项目右上角的 1/1 同色、同字号、右对齐。标题没有自动删除线，文字不变淡。文件内 done 为 true，completedOn 是当天的 YYYY-MM-DD。
- 运行 `ctl quit && ctl launch && ctl doctor && ctl inspect`。标签包含「恢复 评审」。重启截图与完成后状态一致。
- 运行 `ctl click '恢复 评审' && ctl shot restored`。勾号和日期消失，显示 0/1。文件内 done 为 false，completedOn 不再存在。

## Gotchas

多条待办时，未完成项始终在前。勾选后进入对应日期组，再次取消后回到未完成区。核实未勾选控件边框可见。检查其他列的进度保持不变。
