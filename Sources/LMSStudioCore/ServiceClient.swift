import Darwin
import Foundation

public enum ServiceClientError: Error, LocalizedError, Equatable, Sendable {
    case notRunning
    case unreachable
    case invalidResponse
    case rejected(String)
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .notRunning:
            return "model-service is not running."
        case .unreachable:
            return "Could not reach model-service."
        case .invalidResponse:
            return "Received an unexpected response from model-service."
        case .rejected(let reason):
            return reason.isEmpty ? "Connection rejected by model-service." : reason
        case .failed(let reason):
            return reason.isEmpty ? "The service request failed." : reason
        }
    }
}

public struct LoadedModelStatus: Codable, Equatable, Identifiable, Sendable {
    public var id: String { "\(app)::\(model)" }
    public var app: String
    public var model: String
    public var bytes: UInt64
    public var busy: Bool
    public var idleSeconds: UInt64
    public var capability: String?
    public var sleeping: Bool

    public init(
        app: String,
        model: String,
        bytes: UInt64,
        busy: Bool,
        idleSeconds: UInt64 = 0,
        capability: String? = nil,
        sleeping: Bool = false
    ) {
        self.app = app
        self.model = model
        self.bytes = bytes
        self.busy = busy
        self.idleSeconds = idleSeconds
        self.capability = capability
        self.sleeping = sleeping
    }

    enum CodingKeys: String, CodingKey {
        case app, model, bytes, busy, idleSeconds, capability, sleeping
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        app = try c.decode(String.self, forKey: .app)
        model = try c.decode(String.self, forKey: .model)
        bytes = try c.decode(UInt64.self, forKey: .bytes)
        busy = try c.decode(Bool.self, forKey: .busy)
        idleSeconds = try c.decodeIfPresent(UInt64.self, forKey: .idleSeconds) ?? 0
        capability = try c.decodeIfPresent(String.self, forKey: .capability)
        sleeping = try c.decodeIfPresent(Bool.self, forKey: .sleeping) ?? false
    }
}

public struct ServiceStatus: Codable, Equatable, Sendable {
    public var limit: UInt64
    public var used: UInt64
    public var models: [LoadedModelStatus]
    public var pressure: String
    public var idleSeconds: UInt64

    public init(
        limit: UInt64,
        used: UInt64,
        models: [LoadedModelStatus],
        pressure: String = "normal",
        idleSeconds: UInt64 = 300
    ) {
        self.limit = limit
        self.used = used
        self.models = models
        self.pressure = pressure
        self.idleSeconds = idleSeconds
    }

    enum CodingKeys: String, CodingKey {
        case limit, used, models, pressure, idleSeconds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        limit = try c.decode(UInt64.self, forKey: .limit)
        used = try c.decode(UInt64.self, forKey: .used)
        models = try c.decodeIfPresent([LoadedModelStatus].self, forKey: .models) ?? []
        pressure = try c.decodeIfPresent(String.self, forKey: .pressure) ?? "normal"
        idleSeconds = try c.decodeIfPresent(UInt64.self, forKey: .idleSeconds) ?? 300
    }
}

/// Wire messages matching `lms-core/crates/client/src/protocol.rs` (VERSION = 1).
public enum ServiceProtocol {
    public static let version = 1

    public struct HelloMessage: Encodable, Equatable, Sendable {
        public let type = "hello"
        public let version: Int
        public let app: String

        public init(version: Int = ServiceProtocol.version, app: String) {
            self.version = version
            self.app = app
        }
    }

    public struct StatusMessage: Encodable, Equatable, Sendable {
        public let type = "status"
        public let request: UInt64

        public init(request: UInt64 = 1) {
            self.request = request
        }
    }

    public struct SleepAllMessage: Encodable, Equatable, Sendable {
        public let type = "sleepAll"
        public let request: UInt64

        public init(request: UInt64 = 1) {
            self.request = request
        }
    }

    public struct SleepMessage: Encodable, Equatable, Sendable {
        public let type = "sleep"
        public let request: UInt64
        public let app: String?

        public init(request: UInt64 = 1, app: String? = nil) {
            self.request = request
            self.app = app
        }
    }

    public struct Reply: Decodable, Equatable, Sendable {
        public let type: String
        public let version: Int?
        public let request: UInt64?
        public let status: ServiceStatus?
        public let requested: UInt32?
        public let reason: String?
    }

    public static func encodeLine<T: Encodable>(_ message: T) throws -> Data {
        var data = try JSONEncoder().encode(message)
        data.append(0x0A)
        return data
    }

    public static func decodeLine(_ data: Data) throws -> Reply {
        try JSONDecoder().decode(Reply.self, from: data)
    }
}

/// Lightweight POSIX Unix domain socket JSONL client for `model-service`.
public struct ServiceClient: Sendable {
    public let socketPath: String
    public let app: String
    public let timeout: TimeInterval

    public init(
        folder: URL = .applicationSupportDirectory.appending(path: "LocalModelService"),
        app: String = "com.pocketdistro.lms-studio",
        timeout: TimeInterval = 5
    ) {
        self.socketPath = folder.appending(path: "service.sock").path(percentEncoded: false)
        self.app = Self.normalizeAppName(app)
        self.timeout = timeout
    }

    public func status() async throws -> ServiceStatus {
        try await run { call in
            try call.send(ServiceProtocol.StatusMessage(request: 1))
            while true {
                let reply = try call.receive()
                switch reply.type {
                case "status":
                    guard let status = reply.status else { throw ServiceClientError.invalidResponse }
                    return status
                case "failed":
                    throw ServiceClientError.failed(reply.reason ?? "")
                default:
                    continue
                }
            }
        }
    }

    /// Requests all idle models across shared and Direct-mode apps to unload.
    @discardableResult
    public func sleepAll() async throws -> UInt32 {
        try await run { call in
            try call.send(ServiceProtocol.SleepAllMessage(request: 1))
            while true {
                let reply = try call.receive()
                switch reply.type {
                case "slept":
                    return reply.requested ?? 0
                case "failed":
                    throw ServiceClientError.failed(reply.reason ?? "")
                default:
                    continue
                }
            }
        }
    }

    /// Requests one capability or app lease to unload.
    @discardableResult
    public func sleep(app targetApp: String) async throws -> UInt32 {
        try await run { call in
            try call.send(ServiceProtocol.SleepMessage(request: 1, app: targetApp))
            while true {
                let reply = try call.receive()
                switch reply.type {
                case "slept":
                    return reply.requested ?? 0
                case "failed":
                    throw ServiceClientError.failed(reply.reason ?? "")
                default:
                    continue
                }
            }
        }
    }

    private func run<T: Sendable>(_ operation: @escaping @Sendable (ServiceCall) throws -> T) async throws -> T {
        let socketPath = self.socketPath
        let app = self.app
        let timeout = self.timeout
        let call = ServiceCall(timeout: timeout)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Thread.detachNewThread {
                    continuation.resume(with: Result {
                        try call.connect(to: socketPath)
                        defer { call.closeSocket() }
                        try call.send(ServiceProtocol.HelloMessage(app: app))
                        let greeting = try call.receive()
                        switch greeting.type {
                        case "welcome":
                            return try operation(call)
                        case "rejected":
                            throw ServiceClientError.rejected(greeting.reason ?? "")
                        default:
                            throw ServiceClientError.invalidResponse
                        }
                    })
                }
            }
        } onCancel: {
            call.cancel()
        }
    }

    /// The service allows lowercase letters, digits, hyphens, and dots in at least two dot-separated parts.
    public static func normalizeAppName(_ name: String) -> String {
        let allowed = name.lowercased().map { character in
            character.isASCII && (character.isLetter || character.isNumber || character == ".") ? character : "-"
        }
        let cleaned = String(allowed)
        return cleaned.contains(".") ? cleaned : "local." + cleaned
    }
}

private final class ServiceCall: @unchecked Sendable {
    private static let pollIntervalMicros: Int32 = 50_000

    private let deadline: ContinuousClock.Instant
    private let lock = NSLock()
    private var isCancelled = false
    private var descriptor: Int32 = -1
    private var received = Data()

    init(timeout: TimeInterval) {
        self.deadline = .now + .seconds(timeout)
    }

    func cancel() {
        lock.withLock { isCancelled = true }
    }

    func closeSocket() {
        if descriptor >= 0 {
            Darwin.close(descriptor)
            descriptor = -1
        }
    }

    func connect(to path: String) throws {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let fits = withUnsafeMutableBytes(of: &address.sun_path) { space in
            guard path.utf8.count < space.count else { return false }
            space.copyBytes(from: path.utf8)
            return true
        }
        guard fits else { throw ServiceClientError.notRunning }

        descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw ServiceClientError.unreachable }
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)

        var tv = timeval(tv_sec: 0, tv_usec: Self.pollIntervalMicros)
        var yes: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            closeSocket()
            throw ServiceClientError.notRunning
        }
    }

    private func check() throws {
        let code = errno
        if lock.withLock({ isCancelled }) {
            throw CancellationError()
        }
        guard code == EAGAIN || code == EINTR, .now < deadline else {
            throw ServiceClientError.unreachable
        }
    }

    func send<T: Encodable>(_ message: T) throws {
        let data = try ServiceProtocol.encodeLine(message)
        try data.withUnsafeBytes { bytes in
            var rest = bytes[...]
            while !rest.isEmpty {
                let count = write(descriptor, UnsafeRawBufferPointer(rebasing: rest).baseAddress, rest.count)
                if count > 0 {
                    rest = rest.dropFirst(count)
                } else {
                    try check()
                }
            }
        }
    }

    func receive() throws -> ServiceProtocol.Reply {
        while true {
            if let end = received.firstIndex(of: 0x0A) {
                let lineData = Data(received[..<end])
                received = Data(received[(end + 1)...])
                guard let reply = try? ServiceProtocol.decodeLine(lineData) else {
                    throw ServiceClientError.invalidResponse
                }
                return reply
            }
            var buffer = [UInt8](repeating: 0, count: 4096)
            let count = read(descriptor, &buffer, buffer.count)
            if count > 0 {
                received.append(contentsOf: buffer[..<count])
            } else if count == 0 {
                throw ServiceClientError.unreachable
            } else {
                try check()
            }
        }
    }
}
