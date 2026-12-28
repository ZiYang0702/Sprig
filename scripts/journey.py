#!/usr/bin/env python3

import json
import shlex
import subprocess
import sys
import tempfile
import time
import traceback
from datetime import date
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
CONTROL = ROOT / "scripts" / "control"

FIRST_DRAFT = ("核对上线清单", "等法务确认隐私文案。", False)
FIRST_TASK = ("核对发布清单", "补上回滚步骤和负责人。", False)
RENAMED_PROJECT = "网站发布"
FORMATS = (("加粗", "bold", 0, 2), ("下划线", "underline", 2, 4), ("删除线", "strike", 4, 6))
SAMPLE = {
    RENAMED_PROJECT: [
        FIRST_TASK,
        ("整理试用反馈", "", False),
        ("预约演示时间", "周四下午留半小时。", False),
        ("同步本周里程碑", "", True),
    ],
    "每周简报": [
        ("调整摘要模板", "保留来源链接，压成三条。", False),
        ("检查定时提醒", "", False),
        ("回放两条边界用例", "覆盖空输入和长消息。", True),
    ],
    "个人事务": [
        ("预约展览门票", "优先周五上午。", False),
        ("给阳台植物换盆", "", False),
        ("续借图书馆的书", "", True),
    ],
}


class Journey:
    def __init__(self, run_dir, evidence, log):
        self.run_dir = run_dir
        self.evidence = evidence
        self.log = log

    def control(self, action, *args):
        command = [str(CONTROL), str(self.run_dir), action, *args]
        print(shlex.join(command), file=self.log, flush=True)
        result = subprocess.run(
            command, cwd=ROOT, capture_output=True, encoding="utf-8"
        )
        for output in (result.stdout, result.stderr):
            if output:
                print(output.rstrip(), file=self.log, flush=True)
        result.check_returncode()
        return result.stdout

    def click(self, label):
        self.control("click", label)

    def create_project(self, name):
        self.click("新建项目")
        self.control("fill", "项目名称", name)
        self.click("创建")

    def save_task(self, entry, title, note):
        self.click(entry)
        self.control("fill", "待办内容", title)
        if note:
            self.control("fill", "备注", note)
        self.click("保存")

    def inspect(self, *required_labels, absent=()):
        view = json.loads(self.control("inspect"))
        labels = set(view["labels"])
        if (view["footer"] or labels.intersection({"向左翻页", "向右翻页"}) or
                any(text in view["text"] for text in ("项待办 ·", "本地保存", "保存中…", "显隐"))):
            raise AssertionError("面板仍显示底栏、翻页按钮或状态文字")
        missing = set(required_labels) - labels
        unexpected = set(absent) & labels
        if missing or unexpected:
            raise AssertionError(f"缺少标签 {missing!r}，意外出现 {unexpected!r}")
        return view

    def wait_for_board(self, expected):
        path = self.run_dir / "board.json"
        expected_tasks = {name: sorted(tasks) for name, tasks in expected.items()}
        deadline = time.monotonic() + 5
        while True:
            try:
                board = json.loads(path.read_text(encoding="utf-8"))
                actual = read_tasks(board)
                if actual == expected_tasks:
                    print(json.dumps(board, ensure_ascii=False), file=self.log, flush=True)
                    return board
                detail = f"预期 {expected_tasks!r}，实际 {actual!r}"
            except (FileNotFoundError, json.JSONDecodeError) as error:
                detail = str(error)
            if time.monotonic() >= deadline:
                raise AssertionError(f"等待 {path.name} 写入超时。{detail}")
            time.sleep(0.05)

    def verify_evidence(self):
        png = self.evidence / "final.png"
        video = self.evidence / "panel.mp4"
        with png.open("rb") as file:
            if file.read(8) != b"\x89PNG\r\n\x1a\n" or png.stat().st_size <= 24:
                raise AssertionError(f"截图无效 {png}")
        with video.open("rb") as file:
            if file.read(8)[4:] != b"ftyp" or video.stat().st_size <= 24:
                raise AssertionError(f"录屏无效 {video}")


def read_tasks(board):
    if type(board["version"]) is not int or board["version"] != 1:
        raise AssertionError(f"未知看板版本 {board['version']!r}")
    if not isinstance(board["projects"], list):
        raise AssertionError("项目必须保存为列表")
    projects = {}
    project_ids = set()
    for project in board["projects"]:
        name = project["name"]
        project_id = project["id"]
        if not isinstance(project_id, str) or not project_id or project_id in project_ids:
            raise AssertionError(f"项目 ID 无效 {project!r}")
        if name in projects:
            raise AssertionError(f"项目重名 {name!r}")
        project_ids.add(project_id)
        tasks = []
        task_ids = set()
        if not isinstance(project["tasks"], list):
            raise AssertionError(f"{name!r} 的待办必须保存为列表")
        for task in project["tasks"]:
            task_id = task["id"]
            if not isinstance(task_id, str) or not task_id or task_id in task_ids:
                raise AssertionError(f"待办 ID 无效 {task!r}")
            if type(task["done"]) is not bool:
                raise AssertionError(f"完成状态无效 {task!r}")
            task_ids.add(task_id)
            tasks.append((task["title"], task["note"], task["done"]))
        projects[name] = sorted(tasks)
    return projects


def require_task_order(view, expected):
    project = next(project for project in view["projects"] if project["name"] == RENAMED_PROJECT)
    actual = [task["title"] for task in project["tasks"]]
    if actual != expected:
        raise AssertionError(f"任务排序预期 {expected!r}，实际 {actual!r}")
    return project["tasks"]


def verify_task_features(journey):
    first, second, third, completed = [task[0] for task in SAMPLE[RENAMED_PROJECT]]
    newest_first = [third, second, first, completed]
    pinned_first = [second, third, first, completed]
    journey.click(f"编辑 {first}")
    for field in ("待办内容", "备注"):
        for button, _, start, end in FORMATS:
            journey.control("select", field, f"{start},{end}")
            journey.click(button)
    journey.click("保存")

    journey.click(f"加星标 {second}")
    require_task_order(journey.inspect(f"取消星标 {second}", f"置顶 {second}"), newest_first)
    journey.click(f"置顶 {second}")
    require_task_order(journey.inspect(f"取消置顶 {second}", f"取消星标 {second}"), pinned_first)
    journey.click(f"取消星标 {second}")
    require_task_order(journey.inspect(f"加星标 {second}", f"取消置顶 {second}"), pinned_first)
    journey.click(f"加星标 {second}")
    journey.click(f"取消置顶 {second}")
    require_task_order(journey.inspect(f"置顶 {second}", f"取消星标 {second}"), newest_first)
    journey.click(f"取消星标 {second}")
    journey.click(f"加星标 {first}")
    journey.click(f"置顶 {second}")

    before = date.today().isoformat()
    journey.click(f"完成 {first}")
    done_order = [second, third, first, completed]
    task = require_task_order(journey.inspect(f"恢复 {first}"), done_order)[2]
    verify_task_formatting(task)
    completion = task["date"]
    if not completion or completion["value"] not in {before, date.today().isoformat()}:
        raise AssertionError(f"缺少当天完成日期 {completion!r}")
    journey.click(f"编辑 {first}")
    journey.click("保存")
    task = require_task_order(journey.inspect(f"恢复 {first}"), done_order)[2]
    if task["date"] != completion:
        raise AssertionError(f"编辑更改了完成日期 {task['date']!r}")
    journey.click(f"恢复 {first}")
    verify_feature_rendering(journey)


def verify_feature_rendering(journey):
    titles = [task[0] for task in SAMPLE[RENAMED_PROJECT]]
    first, second = titles[:2]
    view = journey.inspect(f"取消星标 {first}", f"置顶 {first}", f"加星标 {second}", f"取消置顶 {second}")
    tasks = require_task_order(view, [second, first, *titles[2:]])
    verify_task_formatting(tasks[1])
    if tasks[1]["date"] is not None:
        raise AssertionError(f"恢复后的任务仍显示完成日期 {tasks[1]['date']!r}")


def verify_task_formatting(task):
    if task["opacity"] != 1:
        raise AssertionError(f"任务内容被淡化 {task!r}")
    actual = [
        (char, tuple(style for _, style, _, _ in FORMATS if run[style]))
        for run in task["runs"] for char in run["text"]
    ]
    expected = [
        (char, tuple(style for _, style, start, end in FORMATS if start <= index < end))
        for text in FIRST_TASK[:2] for index, char in enumerate(text)
    ]
    if actual != expected:
        raise AssertionError(f"卡片格式预期 {expected!r}，实际 {actual!r}")


def verify_saved_features(board):
    project = next(project for project in board["projects"] if project["name"] == RENAMED_PROJECT)
    tasks = {task["title"]: task for task in project["tasks"]}
    first, second = (tasks[task[0]] for task in SAMPLE[RENAMED_PROJECT][:2])
    if not first.get("starred") or first.get("pinned") or second.get("starred") or not second.get("pinned"):
        raise AssertionError(f"星标或置顶未独立保存 {first!r} {second!r}")
    expected = [{"start": start, "end": end, "style": style} for _, style, start, end in FORMATS]
    for field in ("titleMarks", "noteMarks"):
        actual = sorted(first.get(field, []), key=lambda mark: (mark["start"], mark["end"], mark["style"]))
        if actual != expected:
            raise AssertionError(f"{field} 预期 {expected!r}，实际 {actual!r}")


def rename_project(journey):
    label = "重命名项目 新网站"
    journey.click(label)
    journey.inspect(label, absent=("项目名称",))
    journey.control("dblclick", label)
    journey.control("fill", "项目名称", "取消的改名")
    journey.control("key", "项目名称", "Escape")
    journey.inspect(label, absent=("项目名称", "重命名项目 取消的改名"))
    journey.control("dblclick", label)
    journey.control("fill", "项目名称", RENAMED_PROJECT)
    journey.control("key", "项目名称", "Enter")
    journey.inspect(f"重命名项目 {RENAMED_PROJECT}", absent=(label, "项目名称"))
    journey.wait_for_board({RENAMED_PROJECT: [FIRST_TASK]})


def run_scenario(journey):
    journey.control("launch")
    journey.control("doctor")
    empty_view = journey.inspect("新建项目")
    if empty_view["toolbar"] != ["收起", "固定面板"]:
        raise AssertionError(f"空看板工具栏顺序错误 {empty_view['toolbar']!r}")
    if empty_view["heading"] != {"text": "任务", "graphic": False}:
        raise AssertionError(f"面板标题应为纯文字任务，实际 {empty_view['heading']!r}")
    if not empty_view.get("statusIcon"):
        raise AssertionError("菜单栏应只显示跟随系统配色的猫咪模板图标")
    for visible in (False, True):
        journey.control("click-status")
        if journey.inspect()["visible"] != visible:
            raise AssertionError("点击菜单栏头像未切换面板显隐")
    if any(label.startswith("添加待办到 ") for label in empty_view["labels"]):
        raise AssertionError("首次启动时看板应为空")

    journey.control("shot", "empty")
    journey.control("record")
    time.sleep(.5)
    journey.create_project("新网站")
    journey.wait_for_board({"新网站": []})
    draft_title, draft_note, _ = FIRST_DRAFT
    journey.save_task("添加待办到 新网站", draft_title, draft_note)
    journey.wait_for_board({"新网站": [FIRST_DRAFT]})
    journey.inspect(f"编辑 {draft_title}", f"完成 {draft_title}")

    title, note, _ = FIRST_TASK
    journey.save_task(f"编辑 {draft_title}", title, note)
    journey.wait_for_board({"新网站": [FIRST_TASK]})
    journey.inspect(f"编辑 {title}", f"完成 {title}", absent=(f"编辑 {draft_title}",))
    journey.click(f"完成 {title}")
    journey.inspect(f"恢复 {title}", absent=(f"完成 {title}",))
    journey.wait_for_board({"新网站": [(title, note, True)]})
    journey.click(f"恢复 {title}")
    journey.inspect(f"完成 {title}", absent=(f"恢复 {title}",))
    restored = journey.wait_for_board({"新网站": [FIRST_TASK]})
    if "completedOn" in restored["projects"][0]["tasks"][0]:
        raise AssertionError("恢复后的任务仍保存了完成日期")
    rename_project(journey)

    for project, tasks in SAMPLE.items():
        if project == RENAMED_PROJECT:
            tasks = tasks[1:]
        else:
            journey.create_project(project)
        for title, note, done in tasks:
            journey.save_task(f"添加待办到 {project}", title, note)
            if done:
                journey.click(f"完成 {title}")

    verify_task_features(journey)
    time.sleep(.8)
    journey.control("stop")
    before_restart = journey.wait_for_board(SAMPLE)
    verify_saved_features(before_restart)
    journey.control("quit")
    journey.control("launch")
    after_restart = journey.wait_for_board(SAMPLE)
    if before_restart != after_restart:
        raise AssertionError("重启改动了看板数据")

    labels = [f"添加待办到 {project}" for project in SAMPLE]
    notes = []
    for tasks in SAMPLE.values():
        for title, note, done in tasks:
            labels.append(f"编辑 {title}")
            labels.append(f"恢复 {title}" if done else f"完成 {title}")
            if note:
                notes.append(note)
    view = journey.inspect(*labels)
    completed = [box["fill"] for box in view["checks"] if box["checked"] == "true"]
    if not completed or any(color != "rgb(252, 184, 39)" for color in completed):
        raise AssertionError(f"完成标记未使用备忘录的金黄色 {completed!r}")
    if len(view['checks']) != sum(map(len,SAMPLE.values())):
        raise AssertionError('任务勾选框数量不符')
    if any(box['border'] != 'solid' or box['width'] == '0px' for box in view['checks']):
        raise AssertionError('任务勾选框边框不可见')
    saved = {task["title"]: task for project in after_restart["projects"] for task in project["tasks"]}
    for project in view["projects"]:
        for task in project["tasks"]:
            disk = saved[task["title"]]
            if disk["done"]:
                completed_on = date.fromisoformat(disk["completedOn"])
                expected = {"value": completed_on.isoformat(),
                            "label": f"{completed_on.month}/{completed_on.day}",
                            "fits": True, "aligned": True, "matchesCount": True}
                if task["date"] != expected or task["opacity"] != 1 or any(run["strike"] for run in task["runs"]):
                    raise AssertionError(f"重启后的完成日期或样式不正确 {task!r}")
            elif task["date"] is not None or "completedOn" in disk:
                raise AssertionError(f"未完成的任务带有完成日期 {task!r}")
    missing_notes = [note for note in notes if note not in view["text"]]
    if missing_notes:
        raise AssertionError(f"重启后画面缺少备注 {missing_notes!r}")
    verify_feature_rendering(journey)
    journey.control("shot", "final")
    (journey.evidence / "saved.json").write_bytes((journey.run_dir / "board.json").read_bytes())
    verify_navigation(journey)


def verify_navigation(journey):
    toolbar = journey.inspect()["toolbar"]
    if toolbar != ["收起", "固定面板", "纵向排列", "回顾", "新建项目"]:
        raise AssertionError(f"项目看板工具栏顺序错误 {toolbar!r}")
    journey.click("固定面板")
    journey.inspect("取消固定")
    journey.click("取消固定")
    journey.click("收起")
    if journey.inspect()["visible"]:
        raise AssertionError("收起后仍可见")
    journey.control("show")
    journey.control("doctor")
    journey.create_project("临时")
    journey.click("编辑项目 临时")
    journey.control("fill", "项目名称", "队列")
    journey.click("保存")
    for number in range(10):
        journey.save_task("添加待办到 队列", f"事项{number}", "跟进")
    journey.control("shot", "overflow")
    overflow = journey.inspect("编辑 事项9")
    if not overflow["horizontalBarHidden"]:
        raise AssertionError("项目超出窗口宽度时显示了横向滚动条")
    after = overflow["positions"]
    if after[0][0] <= 0 or after[-1][1] != 0:
        raise AssertionError(f"新增项目或待办未滚动到可见区域 {after}")
    journey.control("scroll", "队列 的待办", "0,1000")
    bottom = journey.inspect()["positions"]
    if bottom[-1][1] <= 0 or bottom[:-1] != after[:-1]:
        raise AssertionError("列内滚动影响了其他项目或未到达底部")
    journey.control("scroll", "队列 的待办", "0,-1000")
    top = journey.inspect()["positions"]
    if top[-1][1] or top[1:-1] != after[1:-1]:
        raise AssertionError("列内滚动影响其他项目或未回到顶部")
    journey.click("编辑 事项9")
    journey.control("fill", "待办内容", "取消的修改")
    journey.click("取消")
    journey.inspect("编辑 事项9", absent=("编辑 取消的修改",))
    journey.click("编辑 事项9")
    journey.click("删除待办")
    journey.click("确认删除")
    journey.inspect("编辑 事项8", absent=("编辑 事项9",))
    journey.control("scroll", "项目看板", "-10000,0")
    if journey.inspect()["positions"][0][0] != 0:
        raise AssertionError("横向滚动未回到首列")
    journey.control("scroll", "项目看板", "10000,0")
    if journey.inspect()["positions"][0][0] < after[0][0]:
        raise AssertionError("横向滚动未到达第四列")
    journey.click("编辑项目 队列")
    journey.click("删除项目")
    journey.click("确认删除")
    journey.inspect(absent=("编辑项目 队列",))
    journey.wait_for_board(SAMPLE)


def main():
    run_dir = Path(tempfile.mkdtemp(prefix="sprig-"))
    evidence = ROOT / "evidence" / run_dir.name
    evidence.mkdir(parents=True, exist_ok=True)
    log_path = evidence / "journey.log"
    with log_path.open("w", encoding="utf-8") as log:
        journey = Journey(run_dir, evidence, log)
        try:
            try:
                run_scenario(journey)
            finally:
                journey.control("cleanup")
            journey.verify_evidence()
        except (Exception, KeyboardInterrupt):
            traceback.print_exc(file=log)
            print(f"Sprig 行程失败，详见 {log_path}", file=sys.stderr)
            return 1
    print(f"Sprig 行程通过，证据见 {evidence}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
