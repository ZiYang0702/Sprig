"""Exercise the CLI against a real, isolated VERIFY app, never the user's board."""
import json
import os
import subprocess
import tempfile
import traceback
from datetime import date, timedelta
from pathlib import Path

from journey import Journey, ROOT


def verify(j):
    def command(action, *, reject=False, **values):
        result = subprocess.run(
            [ROOT / "dist/SprigVerify.app/Contents/MacOS/SprigVerify", "--cli"],
            input=json.dumps(dict(action=action, **values)), text=True, capture_output=True,
            env=dict(os.environ, SPRIG_RUN=str(j.run_dir)), timeout=15)
        print(action, result.returncode, result.stdout, result.stderr, file=j.log, flush=True)
        data = json.loads(result.stdout)
        assert (result.returncode != 0) == reject and data["ok"] == (not reject), data
        return data

    j.control("launch")
    j.control("show")
    j.control("doctor")
    j.create_project("示例项目")
    initial = command("list")
    pid = initial["projects"][0]["id"]
    today = date.fromisoformat(initial["today"])
    yesterday = str(today - timedelta(days=1))

    def add(title, **fields):
        return dict(op="add", projectId=pid, title=title, **fields)

    def plan(*ops):
        return dict(operations=ops, token=command("preview", operations=ops)["token"])

    first = plan(add("确认清单", note="核对第二稿"), add("复核版式", completedOn=str(today)),
                 add("上次回顾", completedOn=yesterday),
                 add("等待反馈", followUpOn=str(today + timedelta(days=1))))
    assert command("list")["projects"] == initial["projects"]
    j.click("添加待办到 示例项目")
    j.control("fill", "待办内容", "我的草稿")
    command("apply", reject=True, **first)
    assert "我的草稿" in j.inspect()["fields"]
    j.click("取消")
    first_revision = command("apply", **first)["revision"]
    view = j.inspect("完成 确认清单", "恢复 复核版式", absent=("恢复 上次回顾",))
    assert len(view["projects"][0]["tasks"]) == 3
    j.control("shot", "grouped")
    j.click("示例项目 的已完成 · " + yesterday)
    j.inspect("恢复 上次回顾")
    command("apply", reject=True, **first)
    command("undo", reject=True, revision=initial["revision"])
    command("undo", revision=first_revision)
    j.inspect(absent=("完成 确认清单", "恢复 复核版式"))

    j.save_task("添加待办到 示例项目", "会议纪要", "只留在备注")
    j.click("编辑 会议纪要")
    j.click("设置跟进日期")
    j.click("明天跟进")
    j.click("保存")
    j.inspect("示例项目 的等待跟进")
    assert command("list", status="waiting")["projects"][0]["tasks"][0]["followUpOn"] == str(today + timedelta(days=1))
    j.click("编辑 会议纪要")
    j.control("choose", "跟进日期", str(today))
    j.click("保存")
    j.inspect("跟进日期")
    j.click("取消")
    j.click("编辑 会议纪要")
    j.click("提前恢复")
    j.click("保存")
    j.inspect("完成 会议纪要", absent=("示例项目 的等待跟进",))
    j.click("完成 会议纪要")
    j.click("回顾")
    review = j.inspect("本周", "工作时区", "复制回顾")["dialogText"]
    assert "会议纪要" in review and "只留在备注" not in review
    j.click("本周")
    assert "会议纪要" in j.inspect()["dialogText"]
    j.control("choose", "工作时区", "Asia/Shanghai")
    assert command("list")["timeZone"] == "Asia/Shanghai"
    j.control("shot", "weekly")
    j.control("choose", "工作时区", "")
    assert "timeZone" not in json.loads((j.run_dir / "board.json").read_text())
    j.click("关闭回顾")

    batch = command("apply", **plan(*(add(f"核对条目 {n:02d}") for n in range(1, 31))))
    stale = plan(add("旧预览"))
    for axis, scroller in [("横排", "示例项目 的待办"), ("竖排", "项目看板")]:
        if axis == "竖排":
            j.click("纵向排列")
        j.control("scroll", scroller, "0,5000")
        view = j.inspect()
        index = 0 if axis == "竖排" else 1
        assert view["positions"][index][1] > 0 and view["addVisible"] == [True], view["positions"]
        j.control("shot", "bottom-vertical" if index == 0 else "bottom-horizontal")
        j.click("添加待办到 示例项目")
        assert j.inspect()["focus"] == "待办内容"
        j.control("fill", "待办内容", axis + "快速新增")
        j.click("保存")
        view = j.inspect("完成 " + axis + "快速新增")
        assert view["projects"][0]["tasks"][0]["title"] == axis + "快速新增"
        assert view["positions"][index][1] < 10, view["positions"]
    command("apply", reject=True, **stale)
    command("undo", reject=True, revision=batch["revision"])
    j.control("quit")
    snapshot = command("list")
    assert len(snapshot["projects"][0]["tasks"]) == 33
    command("apply", **plan(add("离线补录", completedOn=str(today))))
    j.control("launch")
    j.control("show")
    j.control("doctor")
    j.inspect("恢复 离线补录", "完成 竖排快速新增")
    j.control("shot", "reopened")


def main():
    run = Path(tempfile.mkdtemp(prefix="sprig-"))
    proof = ROOT / "evidence" / run.name
    proof.mkdir(parents=True)
    with (proof / "batch.log").open("w") as log:
        journey = Journey(run, proof, log)
        try:
            try:
                verify(journey)
            finally:
                journey.control("cleanup")
        except Exception:
            traceback.print_exc(file=log)
            print(f"Batch verification failed, see {proof}/batch.log")
            return 1
    print(f"Batch verification passed, see {proof}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
