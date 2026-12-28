import Darwin
import Foundation

struct CommandFailure: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        errorDescription = message
    }

    static let busy = CommandFailure("窗口正在编辑或保存，请稍后再试。")
    static let unavailable = CommandFailure("无法连接正在运行的任务，请稍后再试。")
    static let timeout = CommandFailure("通信超时，请先查询最新状态再重试。")
}

// Only the process holding BoardStore's lock creates and removes this endpoint.
final class CommandTransport {
    typealias Handler = @MainActor (Data, DispatchTime) async throws -> Data

    private static let requestLimit = 1024 * 1024
    private static let responseLimit = 32 * requestLimit
    private let listener: DispatchSourceRead
    private let endpoint: Endpoint

    static func runCLI(directory: () throws -> URL) -> Never {
        struct Status: Decodable { let ok: Bool }
        let output: Data
        let success: Bool
        do {
            let request = try receive(STDIN_FILENO, limit: requestLimit, deadline: nil)
            let directory = try directory()
            let result: Data
            do {
                let store = try BoardStore(directory: directory)
                result = try BoardCommands.run(request, store: store)
            } catch BoardStoreError.alreadyRunning {
                result = try sendToApp(request, directory: directory)
            }
            guard let status = try? JSONDecoder().decode(Status.self, from: result) else {
                throw missingReply(for: request, cause: CommandFailure.unavailable)
            }
            output = result
            success = status.ok
        } catch {
            output = failure(error)
            success = false
        }
        FileHandle.standardOutput.write(output + Data([10]))
        exit(success ? EXIT_SUCCESS : EXIT_FAILURE)
    }

    private static func failure(_ error: Error) -> Data {
        let body: [String: Any] = ["ok": false, "error": error.localizedDescription]
        return (try? JSONSerialization.data(withJSONObject: body)) ?? Data(#"{"ok":false,"error":"请求失败"}"#.utf8)
    }

    init(directory: URL, handler: @escaping Handler) throws {
        let endpoint = try Endpoint(directory: directory, create: true)
        let fd = try Self.makeSocket()
        unlink(endpoint.path)
        guard endpoint.withAddress({ bind(fd, $0, $1) }) == 0,
              chmod(endpoint.path, 0o600) == 0, listen(fd, 4) == 0 else {
            close(fd)
            endpoint.remove()
            throw CommandFailure.unavailable
        }

        self.endpoint = endpoint
        let queue = DispatchQueue(label: "Sprig.commands")
        listener = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        // Reject concurrent clients instead of queueing mutations past the client's deadline.
        let slot = DispatchSemaphore(value: 1)
        listener.setEventHandler {
            let client = accept(fd, nil, nil)
            guard client >= 0 else { return }
            guard slot.wait(timeout: .now()) == .success else {
                close(client)
                return
            }
            let deadline = DispatchTime.now() + .seconds(5)
            DispatchQueue.global(qos: .userInitiated).async {
                defer { close(client); slot.signal() }
                guard (try? Self.checkPeer(client)) != nil else { return }
                do {
                    let request = try Self.receive(client, limit: Self.requestLimit, deadline: deadline)
                    let reply = Reply()
                    Task { @MainActor in
                        do {
                            guard DispatchTime.now() < deadline else { throw CommandFailure.timeout }
                            reply.data = try await handler(request, deadline)
                        } catch {
                            reply.data = Self.failure(error)
                        }
                        reply.ready.signal()
                    }
                    guard reply.ready.wait(timeout: deadline) == .success else { return }
                    // Never send a second, contradictory error if the reply was interrupted.
                    try? Self.writeAll(reply.data, to: client, deadline: deadline)
                } catch {
                    try? Self.writeAll(Self.failure(error), to: client, deadline: deadline)
                }
            }
        }
        listener.setCancelHandler { close(fd) }
        listener.resume()
    }

    deinit {
        listener.cancel()
        endpoint.remove()
    }

    private final class Reply {
        let ready = DispatchSemaphore(value: 0)
        var data = Data()
    }

    private static func sendToApp(_ request: Data, directory: URL) throws -> Data {
        let endpoint = try Endpoint(directory: directory, create: false)
        let fd = try makeSocket()
        defer { close(fd) }
        let deadline = DispatchTime.now() + .seconds(10)
        if endpoint.withAddress({ connect(fd, $0, $1) }) != 0 {
            guard errno == EINPROGRESS else { throw CommandFailure.unavailable }
            try waitFor(fd, event: POLLOUT, deadline: deadline)
        }
        try checkPeer(fd)
        try writeAll(request, to: fd, deadline: deadline)
        do {
            guard shutdown(fd, SHUT_WR) == 0 else { throw CommandFailure.unavailable }
            return try receive(fd, limit: responseLimit, deadline: deadline)
        } catch {
            throw missingReply(for: request, cause: error)
        }
    }

    private static func missingReply(for request: Data, cause: Error) -> Error {
        let json = try? JSONSerialization.jsonObject(with: request) as? [String: Any]
        guard let action = json?["action"] as? String, action == "apply" || action == "undo" else {
            return cause
        }
        return CommandFailure("未收到有效回复，\(action) 的写入结果未知。请先用 list 检查看板，再决定是否重试。")
    }

    private static func makeSocket() throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw CommandFailure.unavailable }
        guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0, fcntl(fd, F_SETFD, FD_CLOEXEC) == 0 else {
            close(fd)
            throw CommandFailure.unavailable
        }
        return fd
    }

    private static func checkPeer(_ fd: Int32) throws {
        var uid: uid_t = 0
        var gid: gid_t = 0
        var enabled: Int32 = 1
        guard getpeereid(fd, &uid, &gid) == 0, uid == geteuid(),
              fcntl(fd, F_SETFL, O_NONBLOCK) == 0, fcntl(fd, F_SETFD, FD_CLOEXEC) == 0,
              setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout.size(ofValue: enabled))) == 0
        else { throw CommandFailure.unavailable }
    }

    private static func waitFor(_ fd: Int32, event: Int32, deadline: DispatchTime) throws {
        var descriptor = pollfd(fd: fd, events: Int16(event), revents: 0)
        while true {
            let now = DispatchTime.now()
            guard now < deadline else { throw CommandFailure.timeout }
            let ms = Int32((deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000)
            let ready = poll(&descriptor, 1, ms)
            if ready > 0 { return }
            if ready == 0 { throw CommandFailure.timeout }
            if errno != EINTR { throw CommandFailure.unavailable }
        }
    }

    private static func receive(_ fd: Int32, limit: Int, deadline: DispatchTime?) throws -> Data {
        var buffer = [UInt8](repeating: 0, count: 65536)
        var data = Data()
        while true {
            if let deadline { try waitFor(fd, event: POLLIN, deadline: deadline) }
            let count = read(fd, &buffer, buffer.count)
            if count == 0 { return data }
            if count < 0 {
                if errno == EINTR || errno == EAGAIN { continue }
                throw CommandFailure.unavailable
            }
            guard data.count + count <= limit else { throw CommandFailure("数据超过大小限制。") }
            data.append(contentsOf: buffer.prefix(count))
        }
    }

    private static func writeAll(_ data: Data, to fd: Int32, deadline: DispatchTime) throws {
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                try waitFor(fd, event: POLLOUT, deadline: deadline)
                let count = write(fd, bytes.baseAddress! + offset, bytes.count - offset)
                if count < 0 && (errno == EINTR || errno == EAGAIN) { continue }
                guard count > 0 else { throw CommandFailure.unavailable }
                offset += count
            }
        }
    }
}

// Darwin's sun_path is only 104 bytes. Identify the locked directory independently
// of its path length, Unicode normalization, or a symlink in the supplied run path.
private struct Endpoint {
    let folder: String
    var path: String { folder + "/command.sock" }

    init(directory: URL, create: Bool) throws {
        var info = stat()
        guard stat(directory.path, &info) == 0 else { throw CommandFailure.unavailable }
        folder = "/private/tmp/sprig-\(geteuid())-\(info.st_dev)-\(info.st_ino)"
        if create && mkdir(folder, 0o700) != 0 && errno != EEXIST { throw CommandFailure.unavailable }
        guard lstat(folder, &info) == 0, info.st_uid == geteuid(),
              (info.st_mode & S_IFMT) == S_IFDIR, info.st_mode & 0o777 == 0o700
        else { throw CommandFailure.unavailable }
    }

    func withAddress(_ operation: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Int32 {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let name = Array(path.utf8) + [0]
        guard name.count <= MemoryLayout.size(ofValue: address.sun_path) else { return -1 }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: name) }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                operation($0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }

    func remove() {
        unlink(path)
        rmdir(folder)
    }
}
