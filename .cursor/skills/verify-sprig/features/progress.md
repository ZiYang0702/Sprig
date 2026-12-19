# 完成与进度

勾选后保留划线记录，可以恢复。

## Sub-features

- C1 完成和恢复。
- C2 进度与持久化。

## How to get to it (user POV)

点击待办左侧的圆形勾选框。再次点击带勾控件恢复。列头显示已完成数和总数。

## Driving it with control

Preconditions: 新网站 只有一张未完成的「评审」卡片，见待办和备注第一步。

- 运行 `ctl shot pending && ctl click '完成 评审' && ctl shot done`。核对勾选框、划线和项目右上角的 1/1。文件内 done 为 true。
- 运行 `ctl quit && ctl launch && ctl doctor && ctl inspect`。标签包含「恢复 评审」。重启截图与完成后状态一致。
- 运行 `ctl click '恢复 评审' && ctl shot restored`。划线消失，显示 0/1。文件内 done 为 false。

## Gotchas

任务不因勾选而换位置。核实未勾选控件边框可见。检查其他列的进度保持不变。
