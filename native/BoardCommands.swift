import CryptoKit
import Foundation

enum BoardCommands {
    private typealias Task = Board.Project.Task
    private typealias Fields = [String: String]

    private struct Invalid: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }

    private struct Reply: Encodable {
        let ok = true
        var revision: String
        let today: String
        let timeZone: String
        var projects: [Board.Project]?
        var changes: [Fields]?
        var token: String?
    }

    private static func digest(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return SHA256.hash(data: try encoder.encode(value)).map { String(format: "%02x", $0) }.joined()
    }

    static func revision(_ board: Board) throws -> String {
        try digest(board)
    }

    static func run(_ data: Data, store: BoardStore) throws -> Data {
        guard var json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let action = json.removeValue(forKey: "action") as? String else {
            throw Invalid("请输入包含 action 的 JSON 对象。")
        }
        let ops = json.removeValue(forKey: "operations")
        guard let fields = json as? Fields else { throw Invalid("参数应为字符串。") }

        var board = try store.load()
        guard let zone = TimeZone(identifier: board.timeZone ?? TimeZone.current.identifier) else {
            throw Invalid("请先在应用中选择有效的工作时区。")
        }
        let dates = DateFormatter()
        dates.locale = Locale(identifier: "en_US_POSIX")
        dates.timeZone = zone
        dates.dateFormat = "yyyy-MM-dd"
        let today = dates.string(from: Date())
        // Validate calendar dates independently of daylight saving transitions.
        dates.timeZone = TimeZone(secondsFromGMT: 0)
        func validate(_ value: String?) throws {
            guard let value else { return }
            guard value.utf8.count == 10, let date = dates.date(from: value),
                  dates.string(from: date) == value else { throw Invalid("日期应为有效的 YYYY-MM-DD。") }
        }

        let before = try revision(board)
        var reply = Reply(revision: before, today: today, timeZone: zone.identifier)
        switch action {
        case "list":
            guard ops == nil else { throw Invalid("list 不接受 operations。") }
            try check(fields, ["projectId", "status", "from", "to"])
            let status = fields["status"] ?? "all"
            guard ["all", "open", "todo", "waiting", "done"].contains(status) else {
                throw Invalid("status 可选 all、open、todo、waiting 或 done。")
            }
            let from = fields["from"], to = fields["to"]
            try validate(from)
            try validate(to)
            if let from, let to, from > to { throw Invalid("from 不能晚于 to。") }
            var projects = board.projects
            if let id = fields["projectId"] {
                projects = projects.filter { $0.id == id }
                guard !projects.isEmpty else { throw Invalid("找不到指定项目。") }
            }
            for i in projects.indices {
                projects[i].tasks.removeAll { task in
                    let state = task.done ? "done" : (task.followUpOn ?? "") > today ? "waiting" : "todo"
                    if status != "all" && status != state && !(status == "open" && !task.done) { return true }
                    if from == nil && to == nil { return false }
                    guard task.done, let day = task.completedOn else { return true }
                    return day < (from ?? day) || day > (to ?? day)
                }
            }
            reply.projects = projects
        case "preview", "apply":
            let apply = action == "apply"
            try check(fields, apply ? ["token"] : [])
            guard let operations = ops as? [Fields], !operations.isEmpty else {
                throw Invalid("operations 应为非空数组，每项的字段值均为字符串。")
            }
            let token = try digest([["revision": before, "today": today, "timeZone": zone.identifier]] + operations)
            guard !apply || token == fields["token"] else {
                throw Invalid("缺少有效确认或看板、工作日、操作已变化，请重新预览。")
            }
            for op in operations {
                try validate(op["completedOn"])
                try validate(op["followUpOn"])
            }
            let changes = try plan(operations, board: &board, today: today, preview: !apply)
            if !apply { reply.token = token }
            reply.changes = changes
        case "undo":
            guard ops == nil && fields.count == 1 && fields["revision"] == before else {
                throw Invalid("undo 只接受目标批次 apply 返回的 revision，且必须与当前看板一致。")
            }
            board = try store.batchBackup()
        default:
            throw Invalid("action 可选 list、preview、apply 或 undo。")
        }
        let writes = action == "apply" || action == "undo"
        if writes { reply.revision = try revision(board) }
        let response = try JSONEncoder().encode(reply)
        if writes { try store.save(board, batch: action == "apply") }
        return response
    }

    private static func check(_ fields: Fields, _ allowed: Set<String>) throws {
        if let key = fields.keys.first(where: { !allowed.contains($0) }) {
            throw Invalid("不支持参数「\(key)」。")
        }
    }

    private struct Title: Hashable {
        let project: Int
        let title: String
        let day: String?

        init(_ task: Task, _ project: Int) {
            self.project = project
            title = task.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            day = task.done ? (task.completedOn ?? "") : nil
        }
    }

    private static func plan(_ operations: [Fields], board: inout Board, today: String,
                             preview: Bool) throws -> [Fields] {
        guard !board.projects.isEmpty else { throw Invalid("请先在应用中创建项目，再用 list 获取项目 ID。") }
        var projects: [String: Int] = [:]
        var tasks: [String: (Int, Int)] = [:]
        var titles: [Title: Int] = [:]
        for (i, project) in board.projects.enumerated() {
            guard projects.updateValue(i, forKey: project.id) == nil else { throw Invalid("项目 ID 重复。") }
            for (j, task) in project.tasks.enumerated() {
                guard tasks.updateValue((i, j), forKey: task.id) == nil else { throw Invalid("任务 ID 重复。") }
                titles[Title(task, i), default: 0] += 1
            }
        }

        var front: [Int: [Task]] = [:]
        var moved = Set<String>()
        var changes: [Fields] = []
        for op in operations {
            let kind = op["op"] ?? ""
            let day = op["completedOn"]
            if let day, day > today { throw Invalid("完成日期不能晚于今天。") }
            let i: Int
            var task: Task
            if kind == "add" {
                try check(op, ["op", "projectId", "title", "note", "completedOn", "followUpOn"])
                guard let id = op["projectId"], let index = projects[id] else { throw Invalid("请指定有效的 projectId。") }
                i = index
                guard day == nil || op["followUpOn"] == nil else { throw Invalid("已完成事项不能设置跟进日期。") }
                task = Task(id: UUID().uuidString, title: op["title"] ?? "", note: op["note"] ?? "",
                            done: day != nil, completedOn: day, starred: nil, pinned: nil,
                            titleMarks: nil, noteMarks: nil, followUpOn: op["followUpOn"])
            } else {
                guard kind == "complete" || kind == "edit" else { throw Invalid("op 可选 add、complete 或 edit。") }
                guard let id = op["id"], let (project, index) = tasks.removeValue(forKey: id) else {
                    throw Invalid("找不到任务或同一批次重复指定了任务 ID。")
                }
                i = project
                task = board.projects[i].tasks[index]
                titles[Title(task, i), default: 0] -= 1
                if kind == "complete" {
                    try check(op, ["op", "id", "completedOn"])
                    guard !task.done || (task.completedOn == nil && day != nil) else {
                        throw Invalid("「\(task.title)」已完成。")
                    }
                    task.done = true
                    task.completedOn = day ?? today
                    task.followUpOn = nil
                    moved.insert(id)
                } else {
                    try check(op, ["op", "id", "title", "note"])
                    let title = op["title"] ?? task.title, note = op["note"] ?? task.note
                    guard title != task.title || note != task.note else { throw Invalid("编辑内容没有变化。") }
                    if (title != task.title && task.titleMarks?.isEmpty == false) ||
                        (note != task.note && task.noteMarks?.isEmpty == false) {
                        throw Invalid("请在应用中修改带有文字格式的字段。")
                    }
                    if title != task.title { task.title = title }
                    if note != task.note { task.note = note }
                    board.projects[i].tasks[index] = task
                }
            }
            let key = Title(task, i)
            guard !key.title.isEmpty else { throw Invalid("任务标题不能为空。") }
            guard titles[key, default: 0] == 0 else { throw Invalid("项目内存在重复事项「\(task.title)」。") }
            titles[key, default: 0] += 1
            if kind != "edit" { front[i, default: []].append(task) }

            var change = ["op": kind, "projectId": board.projects[i].id, "title": task.title, "note": task.note]
            if kind != "add" || !preview { change["id"] = task.id }
            change["completedOn"] = task.completedOn
            change["followUpOn"] = task.followUpOn
            changes.append(change)
        }
        for (i, added) in front {
            board.projects[i].tasks = added + board.projects[i].tasks.filter { !moved.contains($0.id) }
        }
        return changes
    }
}
