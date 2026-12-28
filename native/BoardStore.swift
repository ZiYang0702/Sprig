import CryptoKit
import Darwin
import Foundation

struct Board: Codable {
    struct Project: Codable {
        struct Task: Codable {
            let id: String
            var title: String
            var note: String
            struct Mark: Codable {
                enum Style: String, Codable { case bold, underline, strike }
                let start: Int
                let end: Int
                let style: Style
            }

            var done: Bool
            var completedOn: String?
            let starred: Bool?
            let pinned: Bool?
            let titleMarks: [Mark]?
            let noteMarks: [Mark]?
            var followUpOn: String? = nil
        }

        let id: String
        let name: String
        var tasks: [Task]
    }

    enum Layout: String, Codable { case horizontal, vertical }
    let layout: Layout?
    let version: Int
    var projects: [Project]
    var timeZone: String? = nil
}

enum BoardStoreError: LocalizedError {
    case badBoard
    case damagedFile
    case readFailed
    case writeFailed
    case inaccessibleDirectory
    case alreadyRunning
    case undoUnavailable

    var errorDescription: String? {
        switch self {
        case .badBoard: "任务数据格式不正确。"
        case .damagedFile: "任务文件损坏或版本不受支持，原文件已保留。"
        case .readFailed: "无法读取任务文件。"
        case .writeFailed: "无法保存任务，请检查磁盘空间和文件权限。"
        case .inaccessibleDirectory: "无法打开任务的数据目录。"
        case .alreadyRunning: "任务已在运行。"
        case .undoUnavailable: "没有可撤销的批量操作，或看板和备份已变化。"
        }
    }
}

final class BoardStore {
    private let boardURL: URL
    private let backupURL: URL
    private let undoURL: URL
    private let lock: Int32

    init(directory: URL) throws {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw BoardStoreError.inaccessibleDirectory
        }

        let lockPath = directory.appendingPathComponent(".sprig.lock").path
        let descriptor = open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else { throw BoardStoreError.inaccessibleDirectory }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let busy = errno == EWOULDBLOCK
            close(descriptor)
            throw busy ? BoardStoreError.alreadyRunning : BoardStoreError.inaccessibleDirectory
        }

        lock = descriptor
        boardURL = directory.appendingPathComponent("board.json")
        backupURL = directory.appendingPathComponent("board.json.bak")
        undoURL = directory.appendingPathComponent(".sprig.batch")
    }

    deinit {
        close(lock)
    }

    func load() throws -> Board {
        guard let data = try readBoard() else { return Board(layout: nil, version: 1, projects: []) }
        return try decodeFile(data)
    }

    // Bind the single existing backup to both sides of the last batch. An
    // interrupted save or a later UI edit must never restore a different pair.
    private func batchKey(_ before: Data, _ after: Data) -> Data {
        Data(SHA256.hash(data: before)) + Data(SHA256.hash(data: after))
    }

    func batchBackup() throws -> Board {
        guard let current = try readBoard(),
              let key = try? Data(contentsOf: undoURL),
              let backup = try? Data(contentsOf: backupURL),
              key == batchKey(backup, current) else { throw BoardStoreError.undoUnavailable }
        return try decodeFile(backup)
    }

    func save(_ board: Board, batch: Bool = false) throws {
        guard board.version == 1 else { throw BoardStoreError.badBoard }
        let previous = try readBoard()
        if let previous {
            _ = try decodeFile(previous)
        }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(board)
            if let previous, previous == data { return }
            if let previous {
                try previous.write(to: backupURL, options: .atomic)
                if batch {
                    try batchKey(previous, data).write(to: undoURL, options: .atomic)
                }
            }
            try data.write(to: boardURL, options: .atomic)
            if !batch { try? FileManager.default.removeItem(at: undoURL) }
        } catch {
            throw BoardStoreError.writeFailed
        }
    }

    private func readBoard() throws -> Data? {
        do {
            return try Data(contentsOf: boardURL)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch {
            throw BoardStoreError.readFailed
        }
    }

    private func decodeFile(_ data: Data) throws -> Board {
        guard let board = try? JSONDecoder().decode(Board.self, from: data), board.version == 1 else {
            throw BoardStoreError.damagedFile
        }
        return board
    }
}
