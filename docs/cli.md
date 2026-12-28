# 本地批量命令

「任务」运行时由应用处理命令，退出后命令直接取得看板锁。两种模式都操作本机同一份数据。请勿并行编辑 `board.json`。首次使用先在应用中创建项目。

## 查找项目和任务 ID

以下命令使用已安装的应用。每次从标准输入读取一个 JSON 对象，大小上限 1 MiB。标准输出为一行 JSON。成功时 `ok` 为 `true`，同时返回看板修订值 `revision`、工作日 `today` 和工作时区 `timeZone`。失败时返回 `{"ok":false,"error":"原因"}` 并以状态码 1 退出。

```sh
sprig='/Applications/任务.app/Contents/MacOS/Sprig'
echo '{"action":"list"}' | "$sprig" --cli
```

结果的 `projects` 数组包含每个项目的 `id`、`name` 和 `tasks`，任务内也有 `id`。筛选后仍保留空项目。把示例里的 `P` 换成项目 ID，`T` 换成任务 ID。

```sh
echo '{"action":"list","projectId":"P","status":"open"}' | "$sprig" --cli
echo '{"action":"list","status":"done","from":"2026-01-01","to":"2026-01-07"}' | "$sprig" --cli
```

- `status` 默认为 `all`。可选 `todo` 待处理、`waiting` 等待跟进、`open` 全部未完成、`done` 已完成。
- `from` 和 `to` 可单独使用，按完成日期筛选，包含首尾两天。指定任一边界后只返回有完成日期的已完成事项。
- 日期均用 `YYYY-MM-DD`，按看板工作时区计算今天，默认跟随系统。跟进日期晚于今天的事项会等待，到期当天回到待处理。

## 先预览，再确认

```sh
ops='[
  {"op":"add","projectId":"P","title":"整理会议记录","note":"附参会名单"},
  {"op":"add","projectId":"P","title":"核对历史数据","completedOn":"2026-01-02"},
  {"op":"complete","id":"T"}
]'
printf '{"action":"preview","operations":%s}\n' "$ops" | "$sprig" --cli
```

预览不写入。核对返回的 `changes` 后，将下方占位内容换成返回的 `token`。保留同一组操作和顺序，执行以下命令才会写入。新增任务的 ID 可从写入结果的 `changes` 获取。

```sh
token='粘贴预览返回的 token'
printf '{"action":"apply","operations":%s,"token":"%s"}\n' "$ops" "$token" | "$sprig" --cli
```

| 操作 | 必填字段 | 可选字段及效果 |
| --- | --- | --- |
| `add` | `projectId`、`title` | 可加 `note`。指定 `followUpOn` 设置跟进，或指定 `completedOn` 直接补录已完成事项，两者不能同时指定。 |
| `complete` | `id` | 默认今天完成并清除跟进日期。可用 `completedOn` 补录过去的完成日期，也可给缺少完成日期的旧记录补日期。 |
| `edit` | `id`，另需提供 `title` 或 `note`，也可同时提供两者 | 省略的字段保持原样，用空字符串清空备注。带文字格式的字段请在应用中修改。 |

同一批次每个现有任务 ID 只能操作一次。完成日期不能晚于今天。标题去除首尾空白、忽略大小写后查重。每个项目内，未完成事项之间、同一天完成的事项之间不能重名。其他日期的同名历史不影响新增。批量新增按输入顺序前插，面板仍按分组及置顶规则显示。

任何一项验证失败都不会写入整批。预览后看板、工作日、时区或操作变化，需重新预览。应用正在编辑时请先保存或取消草稿。

`apply` 或 `undo` 发出后，如果通信超时或没有收到有效回复，命令会提示「写入结果未知」。此时即使退出码为 1，写入也可能已完成。先用 `list` 核对相关任务和修订值，再决定是否重试。不要自动重发，也不要把新查询的修订值直接用于撤销。

## 撤销最近一次批量写入

```sh
revision='粘贴目标批次 apply 成功返回的 revision'
printf '{"action":"undo","revision":"%s"}\n' "$revision" | "$sprig" --cli
```

请保存每次 `apply` 成功返回的 `revision`。撤销只接受最近一批写入后的修订值，省略或传入过期值都会被拒绝。命令还会校验当前看板和上一版备份 `board.json.bak` 是否与该批写入对应。后续手动修改或备份变化都会阻止撤销。主文件写入失败时会还原之前的备份和撤销记录。撤销成功后不能继续撤销更早批次。
