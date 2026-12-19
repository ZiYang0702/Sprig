---
name: verify-sprig
description: Drive the real macOS menu bar app 任务 in WKWebView. Use for UI checks, screenshots, panel recordings, local persistence, and regression tests.
---

# 验证任务

验证项目排序、跨项目拖动、排列方向和自适应列数时，另跑 [拖拽和排列](features/drag.md) 的 `scripts/check-drag`。它使用系统鼠标，请单独运行。

在 Sprig 项目根目录执行。先读 [功能地图](features/README.md)。使用有图形会话的 macOS 14 或更新版本，装好 Xcode Command Line Tools、Node、npm、Python 3 和 ffmpeg。构建后不需要服务器、账号或网络。

## Launch

第一次运行先执行 `npm ci --ignore-scripts`。之后执行以下命令。测试需要启动 Mac 窗口。受限沙箱中按宿主规则申请 GUI 权限。

```sh
npm run check
npm run verify:build
npm test
```

最后一条等同于 `scripts/journey.py`。它从空目录启动，在真实界面检查纯文字标题、双击改名、格式、星标、置顶与排序。录屏包括创建和修改待办的过程。重启后再次检查渲染和本地数据，最后清理实例。用 `ls -td evidence/sprig-* | head -1` 找最近一次证据。并发运行时以该次日志里的目录为准。

手动操作请在同一个 shell 中运行。跨工具调用要保留 RUN 的绝对路径，或把命令写进一次执行的脚本。

```sh
set -eu
RUN=$(mktemp -d "${TMPDIR:-/tmp}/sprig-XXXXXXXX")
PROOF="$PWD/evidence/$(basename "$RUN")"
ctl() { scripts/control "$RUN" "$@"; }
trap 'ctl cleanup' EXIT
ctl launch
ctl doctor
```

出现 `ready PID` 代表 React 已渲染出主面板，验证驱动能读到窗口。验证构建使用同一套 AppKit、WebKit、React、StyleX 和文件保存代码。每次使用独立 RUN，验证版不注册全局键，不因失焦隐藏，不启用空闲释放。不要用它证明正式版的全局行为。并发实例可以隔离数据，请错开录制时间以免窗口抢焦点。

## Doctor

先运行 `ctl doctor`。它检查 PID、二进制和资源版本、本次目录的身份令牌、窗口可见性、标题与主面板。只读取应用状态。若刚点过收起，先用 `ctl show` 恢复测试窗口。构建变更后清理旧实例再启动。排查失败先看 `$PROOF/control.log`。

## Drive

```sh
ctl inspect
ctl shot before
ctl record
ctl click 新建项目
ctl fill 项目名称 新网站
ctl click 创建
ctl click '添加待办到 新网站'
ctl fill 待办内容 核对清单
ctl fill 备注 等反馈
ctl click 保存
ctl click '完成 核对清单'
ctl stop
ctl inspect
ctl shot after
cp "$RUN/board.json" "$PROOF/saved.json"
ctl quit
ctl launch
ctl doctor
ctl inspect
ctl shot reopened
```

`inspect` 输出控件标签、正文、输入框、勾选框样式、滚动位置、标题、各项目的任务顺序与文字格式。检查 `恢复 核对清单`、划线、1/1、备注和文件内的 done。对照重启前后的界面。驱动使用控件的 aria-label、DOM 事件和 WebKit 文本编辑命令。`ctl key 项目名称 Enter` 会触发该字段处理的键盘事件。`ctl select 备注 '0,2'` 选择开头两个 UTF-16 字符单元。遇到重名，用 `ctl click '完成 核对清单' '' 2` 指定第二个。未指定序号时重名会失败。

## Evidence

每个入口都要记录动作、前后窗口和可观察结果。使用 `ctl shot 名称` 生成 PNG。用 `ctl record`、执行操作、`ctl stop` 生成 panel.mp4。驱动连续捕获当前 WKWebView，按每秒 10 帧编码，无桌面、鼠标或声音。帧采集可能有抖动，不用录屏测延迟。同一目录再次录制会替换视频。保留 control.log 和自动行程的 journey.log。检查图片和视频内容，勿仅凭退出码报成功。不得使用内部状态赋值或预写数据库代替用户路径。验证目录内的 board.json 和 board.json.bak 是保存证据。确认生产文件没有变化。

## Cleanup

```sh
ctl cleanup
trap - EXIT
test ! -e "$RUN" && test -s "$PROOF/after.png" && test -s "$PROOF/panel.mp4"
```

`ctl quit` 只关闭本次进程，保留数据供重启。`ctl cleanup` 只清理本次目录和所属实例。失败也执行 cleanup。不要按进程名结束实例。证据在项目的 `evidence/<RUN 目录名>/`，清理后仍可查阅。

## Helpers

`scripts/control "$RUN" inspect` 可代替以上 ctl 简写。`scripts/journey.py` 运行全自动行程。仅验证构建编译 native/Probe.swift。正式版不提供驱动接口。功能变化后同步更新验证地图。
