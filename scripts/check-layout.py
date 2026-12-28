#!/usr/bin/env python3
from pathlib import Path
import tempfile
import traceback

from journey import Journey, ROOT


def verify(j):
    def check(name, *labels):
        j.control("shot", name)
        view = j.inspect(*labels)
        assert view["dragGeometry"]["viewport"] == [420, 340]
        hidden = set(labels) - set(view["visibleLabels"])
        assert not hidden, hidden

    j.control("launch")
    j.control("compact")
    j.create_project("示例项目")
    j.save_task("添加待办到 示例项目", "核对清单", "")
    j.click("编辑 核对清单")
    j.click("设置跟进日期")
    check("follow", "跟进日期", "明天跟进", "保存", "取消")
    j.click("明天跟进")
    j.click("保存")
    j.inspect("示例项目 的等待跟进")
    j.click("回顾")
    check("review", "本周", "工作时区", "复制回顾", "关闭回顾")
    j.click("本周")
    assert "核对清单" in j.inspect()["dialogText"]
    j.click("关闭回顾")
    j.click("添加待办到 示例项目")
    j.control("fill", "待办内容", "联系客户")
    j.click("设置跟进日期")
    j.click("明天跟进")
    j.click("保存")
    first, second = j.inspect("编辑 核对清单", "编辑 联系客户")["dragGeometry"]["projects"][0]["tasks"]
    x, y, width, height = second["rect"]
    j.control("drag", *map(str, (*first["start"], x + width/2, y + height*0.8)))
    assert not j.inspect()["dialogText"]
    j.control("quit")
    j.control("launch")
    j.control("compact")
    j.control("shot", "reordered")
    view = j.inspect("示例项目 的等待跟进")
    assert [t["title"] for t in view["projects"][0]["tasks"]] == [second["title"], first["title"]]


def main():
    run = Path(tempfile.mkdtemp(prefix="sprig-"))
    proof = ROOT / "evidence" / run.name
    proof.mkdir(parents=True)
    with (proof / "layout.log").open("w") as log:
        journey = Journey(run, proof, log)
        try:
            try:
                verify(journey)
            finally:
                journey.control("cleanup")
        except Exception:
            traceback.print_exc(file=log)
            print(f"Layout verification failed, see {proof}/layout.log")
            return 1
    print(f"Layout verification passed, see {proof}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
