import Foundation

@main
struct BoardCommandsTests {
    typealias JSON = [String: Any]

    static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(UUID().uuidString)
        let store = try BoardStore(directory: directory)
        let file = directory.appendingPathComponent("board.json")
        let backup = directory.appendingPathComponent("board.json.bak")
        var checks = 0
        func check(_ ok: Bool, line: Int = #line) {
            precondition(ok, "check failed at line \(line)")
            checks += 1
        }
        func run(_ action: String, _ fields: JSON = [:]) throws -> JSON {
            var request = fields
            request["action"] = action
            let data = try JSONSerialization.data(withJSONObject: request)
            let response = try BoardCommands.run(data, store: store)
            return try JSONSerialization.jsonObject(with: response) as! JSON
        }
        func reject(_ action: String, _ fields: JSON = [:], line: Int = #line) throws {
            let before = try? Data(contentsOf: file)
            do {
                _ = try run(action, fields)
                fatalError("unexpected success at line \(line)")
            } catch {
                check((try? Data(contentsOf: file)) == before, line: line)
            }
        }
        func ids(_ fields: JSON) throws -> [String] {
            let projects = try run("list", fields)["projects"] as! [JSON]
            return projects.flatMap { ($0["tasks"] as! [JSON]).map { $0["id"] as! String } }
        }

        let add = ["op": "add", "projectId": "p", "title": "Repeat"]
        try reject("preview", ["operations": [add]])
        check(try ids([:]).isEmpty)
        let initial = """
        {"version":1,"layout":"vertical","timeZone":"Pacific/Kiritimati","projects":[
          {"id":"p","name":"Plan","tasks":[
            {"id":"x","title":"Task","note":"N","done":false,"pinned":true,"starred":true,
             "titleMarks":[{"start":0,"end":2,"style":"bold"}],"followUpOn":"2999-12-01"},
            {"id":"y","title":"Next","note":"","done":false,"followUpOn":"2001-02-03"},
            {"id":"z","title":"Repeat","note":"","done":true,"completedOn":"2001-01-01"},
            {"id":"old","title":"Unknown","note":"","done":true}]},
          {"id":"q","name":"Plan","tasks":[]}]}
        """
        try Data(initial.utf8).write(to: file)
        let reply = try run("list")
        let today = reply["today"] as! String
        let zone = TimeZone(identifier: "Pacific/Kiritimati")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let d = calendar.dateComponents([.year, .month, .day], from: Date())
        check(today == String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!))
        check(try ids(["projectId": "q"]).isEmpty)
        check(try ids(["status": "open"]) == ["x", "y"])
        check(try ids(["status": "waiting"]) == ["x"])
        check(try ids(["status": "todo"]) == ["y"])
        check(try ids(["status": "done"]) == ["z", "old"])
        check(try ids(["from": "2001-01-01", "to": "2001-01-01"]) == ["z"])
        try reject("list", ["status": "unknown"])
        try reject("list", ["from": "0000-01-01"])
        try reject("list", ["from": "2001-02-29"])
        try reject("list", ["from": "2001-03-01", "to": "2001-02-01"])
        try reject("undo", ["revision": reply["revision"]!])
        try reject("preview", ["operations": []])
        try reject("preview", ["operations": [["op": "add", "projectId": "q", "title": 3] as JSON]])
        try reject("preview", ["operations": [["op": "add", "projectId": "p", "title": "B",
                                              "followUpOn": today, "completedOn": today]]])
        let complete = ["op": "complete", "id": "x"]
        for invalid in [
            ["op": "add", "projectId": "p", "title": " repeat "],
            ["op": "add", "projectId": "p", "title": "Task"],
            ["op": "add", "projectId": "p", "title": "Repeat", "completedOn": "2001-01-01"],
            ["op": "add", "projectId": "p", "title": "  \n"],
            ["op": "add", "projectId": "p", "title": "A", "followUpOn": "2024-2-29"],
            ["op": "complete", "id": "x", "completedOn": "2024-02-30"],
            ["op": "complete", "id": "x", "completedOn": "2999-01-01"],
            ["op": "complete", "id": "x", "completed": today],
            ["op": "complete", "id": "missing"],
            ["op": "complete", "id": "z"],
            ["op": "edit", "id": "x", "title": "Marked"],
        ] { try reject("preview", ["operations": [add, invalid]]) }
        try reject("preview", ["operations": [complete, complete]])
        let ops = [add, ["op": "add", "projectId": "p", "title": "B", "followUpOn": today],
                   ["op": "add", "projectId": "p", "title": "Repeat", "completedOn": "2000-02-29"],
                   complete, ["op": "complete", "id": "old", "completedOn": "2000-02-29"],
                   ["op": "edit", "id": "y", "note": "updated"]]
        let preview = try run("preview", ["operations": ops])
        let token = preview["token"] as! String
        check(try Data(contentsOf: file) == Data(initial.utf8))
        try reject("apply", ["operations": ops])
        try reject("apply", ["operations": [add], "token": token])
        let request: JSON = ["operations": ops, "token": token]
        try FileManager.default.createDirectory(at: backup, withIntermediateDirectories: false)
        try reject("apply", request)
        try FileManager.default.removeItem(at: backup)
        let applied = try run("apply", request)
        let changes = applied["changes"] as! [JSON]
        let board = try store.load()
        check(try BoardCommands.revision(board) == applied["revision"] as? String)
        let tasks = board.projects[0].tasks
        check(tasks.map(\.title) == ["Repeat", "B", "Repeat", "Task", "Unknown", "Next", "Repeat"])
        check(tasks[0].id == changes[0]["id"] as? String)
        check(tasks[3].id == "x" && tasks[3].followUpOn == nil && tasks[3].completedOn == today)
        check(tasks[3].pinned == true && tasks[3].starred == true && tasks[3].titleMarks?.first?.style == .bold)
        check(tasks[5].note == "updated" && tasks[5].followUpOn == "2001-02-03")
        check(try ids(["status": "todo"]) == [tasks[0].id, tasks[1].id, "y"])
        check(try ids(["from": "2000-02-29", "to": "2000-02-29"]) == [tasks[2].id, "old"])
        try reject("apply", request)
        let target = ["revision": applied["revision"] as! String]
        try reject("undo")
        try reject("undo", ["revision": reply["revision"]!])
        try reject("undo", ["revision": target["revision"]!, "operations": []])
        let undo = try run("undo", target)
        check(undo["revision"] as? String == reply["revision"] as? String)
        try reject("undo", target)
        _ = try run("apply", request)
        let previousRevision = try run("list")["revision"] as! String
        let edit = [["op": "edit", "id": "x", "note": "Plain"]]
        let editToken = try run("preview", ["operations": edit])["token"] as! String
        let editRequest: JSON = ["operations": edit, "token": editToken]
        let editedReply = try run("apply", editRequest)
        let editedTarget = ["revision": editedReply["revision"] as! String]
        let changed = try store.load().projects[0].tasks[3]
        check(changed.note == "Plain" && changed.titleMarks?.first?.style == .bold)
        try reject("undo", ["revision": previousRevision])
        check(try run("undo", editedTarget)["revision"] as? String == previousRevision)
        try reject("undo", editedTarget)
        try reject("undo", ["revision": previousRevision])
        _ = try run("apply", editRequest)
        let previousFile = try Data(contentsOf: backup)
        try Data("{}".utf8).write(to: backup)
        try reject("undo", editedTarget)
        try previousFile.write(to: backup)
        // Let backup and marker updates succeed, then fail the board replacement.
        let next = [["op": "edit", "id": "x", "note": "Next"]]
        let nextToken = try run("preview", ["operations": next])["token"] as! String
        let marker = directory.appendingPathComponent(".sprig.batch")
        let previousMarker = try Data(contentsOf: marker)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
        var edited = try store.load()
        edited.timeZone = nil
        do {
            try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: file.path)
            defer { try! FileManager.default.setAttributes([.immutable: false], ofItemAtPath: file.path) }
            try reject("apply", ["operations": next, "token": nextToken])
            try reject("undo", editedTarget)
            do {
                try store.save(edited)
                fatalError("unexpected save to immutable board")
            } catch BoardStoreError.writeFailed {}
        }
        check(try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted() == files)
        check(try Data(contentsOf: marker) == previousMarker)
        check(try Data(contentsOf: backup) == previousFile)
        check(try run("undo", editedTarget)["revision"] as? String == previousRevision)
        _ = try run("apply", editRequest)
        try store.save(edited)
        try reject("undo", editedTarget)
        try reject("undo", ["revision": BoardCommands.revision(edited)])
        check(try run("list")["timeZone"] as? String == TimeZone.current.identifier)
        print("Board commands: \(checks) checks passed.")
    }
}
