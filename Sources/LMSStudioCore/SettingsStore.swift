import Darwin
import Foundation

/// A file entry inside a multi-file model slot (for example, TTS ONNX + voices.bin).
public struct ModelFileEntry: Codable, Equatable, Sendable {
    public var path: String
    public var sha256: String
    public var size: UInt64

    public init(path: String, sha256: String, size: UInt64) {
        self.path = path
        self.sha256 = sha256
        self.size = size
    }
}

/// Configuration for the shared Speech (STT) model slot in `settings.json`.
public struct SpeechSlot: Equatable, Sendable {
    public var name: String
    public var sha256: String
    public var size: UInt64
    public var language: String?
    public var localPath: String?

    public init(
        name: String,
        sha256: String = "",
        size: UInt64,
        language: String? = nil,
        localPath: String? = nil
    ) {
        self.name = name
        self.sha256 = sha256
        self.size = size
        self.language = language
        self.localPath = localPath
    }
}

/// Configuration for the shared LLM model slot in `settings.json`.
public struct LLMSlot: Equatable, Sendable {
    public var name: String
    public var sha256: String
    public var size: UInt64
    public var engine: String?
    public var contextLength: Int?
    public var port: Int?
    public var localPath: String?

    public init(
        name: String,
        sha256: String = "",
        size: UInt64,
        engine: String? = "llama-server",
        contextLength: Int? = 8192,
        port: Int? = 0,
        localPath: String? = nil
    ) {
        self.name = name
        self.sha256 = sha256
        self.size = size
        self.engine = engine
        self.contextLength = contextLength
        self.port = port
        self.localPath = localPath
    }
}

/// Configuration for the shared Text-to-Speech (TTS) model slot in `settings.json`.
public struct TTSSlot: Equatable, Sendable {
    public var name: String
    public var sha256: String
    public var size: UInt64
    public var files: [ModelFileEntry]?
    public var voice: String?
    public var sampleRate: Int?
    public var localPath: String?

    public init(
        name: String,
        sha256: String = "",
        size: UInt64,
        files: [ModelFileEntry]? = nil,
        voice: String? = "af_heart",
        sampleRate: Int? = 24_000,
        localPath: String? = nil
    ) {
        self.name = name
        self.sha256 = sha256
        self.size = size
        self.files = files
        self.voice = voice
        self.sampleRate = sampleRate
        self.localPath = localPath
    }
}

/// Typed snapshot of `~/Library/Application Support/LocalModelService/settings.json`.
public struct StudioSettings: Equatable, Sendable {
    public static let defaultIdleSeconds: UInt64 = 5 * 60
    public static let minimumMemoryLimitBytes: UInt64 = 4 * 1_073_741_824

    public var memoryLimitBytes: UInt64
    public var idleSeconds: UInt64
    public var modelStore: String?
    public var speech: SpeechSlot?
    public var llm: LLMSlot?
    public var tts: TTSSlot?

    public init(
        memoryLimitBytes: UInt64? = nil,
        idleSeconds: UInt64 = StudioSettings.defaultIdleSeconds,
        modelStore: String? = nil,
        speech: SpeechSlot? = nil,
        llm: LLMSlot? = nil,
        tts: TTSSlot? = nil
    ) {
        let physical = ProcessInfo.processInfo.physicalMemory
        self.memoryLimitBytes = memoryLimitBytes ?? (physical / 2)
        self.idleSeconds = idleSeconds
        self.modelStore = modelStore
        self.speech = speech
        self.llm = llm
        self.tts = tts
    }

    public static func defaultMemoryRange(physicalMemory: UInt64 = ProcessInfo.processInfo.physicalMemory) -> ClosedRange<UInt64> {
        let minBytes = min(minimumMemoryLimitBytes, physicalMemory)
        let maxBytes = max(minBytes, (physicalMemory * 3) / 4)
        return minBytes...maxBytes
    }
}

public enum SettingsStoreError: Error, LocalizedError, Sendable {
    case invalidJSON
    case lockFailed(Int32)
    case directoryCreationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "settings.json is not a valid JSON object."
        case .lockFailed(let code):
            return "Could not acquire settings.lock (errno \(code))."
        case .directoryCreationFailed(let message):
            return "Could not create LocalModelService folder: \(message)"
        }
    }
}

/// Safely reads and writes `settings.json` matching `lms-core/crates/service/src/settings.rs`.
///
/// Writes acquire `settings.lock` via `flock(LOCK_EX)`, preserve any unknown top-level or
/// nested keys, write to `settings.json.new`, and atomically rename into `settings.json`.
public final class SettingsStore: Sendable {
    public let folderURL: URL

    public var settingsURL: URL {
        folderURL.appending(path: "settings.json")
    }

    public var lockURL: URL {
        folderURL.appending(path: "settings.lock")
    }

    public var tempURL: URL {
        folderURL.appending(path: "settings.json.new")
    }

    public static var defaultFolderURL: URL {
        URL.applicationSupportDirectory.appending(path: "LocalModelService")
    }

    public init(folderURL: URL = SettingsStore.defaultFolderURL) {
        self.folderURL = folderURL
    }

    public func load() throws -> StudioSettings {
        let raw = try readRawDictionary()
        return Self.decode(raw)
    }

    /// Reads the raw JSON dictionary so unknown keys can be inspected or preserved.
    public func readRawDictionary() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: settingsURL.path(percentEncoded: false)) else {
            return [:]
        }
        let data = try Data(contentsOf: settingsURL)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SettingsStoreError.invalidJSON
        }
        return object
    }

    /// Updates `settings.json` atomically while preserving every unknown field.
    @discardableResult
    public func update(_ mutate: (inout StudioSettings) -> Void) throws -> StudioSettings {
        try ensureDirectory()
        return try withFileLock {
            var raw = try readRawDictionary()
            var settings = Self.decode(raw)
            mutate(&settings)
            Self.apply(settings, into: &raw)

            let encoded = try JSONSerialization.data(
                withJSONObject: raw,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            )
            let tmpPath = tempURL.path(percentEncoded: false)
            let dstPath = settingsURL.path(percentEncoded: false)
            try encoded.write(to: tempURL, options: [])
            guard rename(tmpPath, dstPath) == 0 else {
                let code = errno
                try? FileManager.default.removeItem(at: tempURL)
                throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
            }
            return settings
        }
    }

    public func save(_ settings: StudioSettings) throws {
        try update { current in
            current = settings
        }
    }

    private func ensureDirectory() throws {
        do {
            try FileManager.default.createDirectory(
                at: folderURL,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
        } catch {
            throw SettingsStoreError.directoryCreationFailed(error.localizedDescription)
        }
    }

    private func withFileLock<T>(_ body: () throws -> T) throws -> T {
        let path = lockURL.path(percentEncoded: false)
        let fd = open(path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else {
            throw SettingsStoreError.lockFailed(errno)
        }
        defer { close(fd) }

        guard flock(fd, LOCK_EX) == 0 else {
            throw SettingsStoreError.lockFailed(errno)
        }
        defer { _ = flock(fd, LOCK_UN) }

        return try body()
    }

    private static func uint64Value(_ value: Any?) -> UInt64? {
        if let n = value as? NSNumber {
            return n.uint64Value
        }
        return nil
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let n = value as? NSNumber {
            return n.intValue
        }
        return nil
    }

    private static func decode(_ raw: [String: Any]) -> StudioSettings {
        let physical = ProcessInfo.processInfo.physicalMemory
        let memoryLimit = uint64Value(raw["memoryLimitBytes"]).map { min($0, physical) } ?? (physical / 2)
        let idleSeconds = uint64Value(raw["idleSeconds"]) ?? StudioSettings.defaultIdleSeconds
        let modelStore = raw["modelStore"] as? String

        var speech: SpeechSlot?
        if let dict = raw["speech"] as? [String: Any], let name = dict["name"] as? String {
            speech = SpeechSlot(
                name: name,
                sha256: dict["sha256"] as? String ?? "",
                size: uint64Value(dict["size"]) ?? 0,
                language: dict["language"] as? String,
                localPath: dict["localPath"] as? String
            )
        }

        var llm: LLMSlot?
        if let dict = raw["llm"] as? [String: Any], let name = dict["name"] as? String {
            llm = LLMSlot(
                name: name,
                sha256: dict["sha256"] as? String ?? "",
                size: uint64Value(dict["size"]) ?? 0,
                engine: dict["engine"] as? String,
                contextLength: intValue(dict["contextLength"]),
                port: intValue(dict["port"]),
                localPath: dict["localPath"] as? String
            )
        }

        var tts: TTSSlot?
        if let dict = raw["tts"] as? [String: Any], let name = dict["name"] as? String {
            var files: [ModelFileEntry]?
            if let rawFiles = dict["files"] as? [[String: Any]] {
                files = rawFiles.compactMap { entry in
                    guard let path = entry["path"] as? String else { return nil }
                    return ModelFileEntry(
                        path: path,
                        sha256: entry["sha256"] as? String ?? "",
                        size: uint64Value(entry["size"]) ?? 0
                    )
                }
            }
            tts = TTSSlot(
                name: name,
                sha256: dict["sha256"] as? String ?? "",
                size: uint64Value(dict["size"]) ?? 0,
                files: files,
                voice: dict["voice"] as? String,
                sampleRate: intValue(dict["sampleRate"]),
                localPath: dict["localPath"] as? String
            )
        }

        return StudioSettings(
            memoryLimitBytes: memoryLimit,
            idleSeconds: idleSeconds,
            modelStore: modelStore,
            speech: speech,
            llm: llm,
            tts: tts
        )
    }

    private static func apply(_ settings: StudioSettings, into raw: inout [String: Any]) {
        raw["memoryLimitBytes"] = settings.memoryLimitBytes
        raw["idleSeconds"] = settings.idleSeconds

        if let modelStore = settings.modelStore {
            raw["modelStore"] = modelStore
        }

        if let speech = settings.speech {
            var dict = (raw["speech"] as? [String: Any]) ?? [:]
            dict["name"] = speech.name
            dict["sha256"] = speech.sha256
            dict["size"] = speech.size
            if let language = speech.language, !language.isEmpty {
                dict["language"] = language
            } else {
                dict["language"] = NSNull()
            }
            if let localPath = speech.localPath {
                dict["localPath"] = localPath
            } else {
                dict.removeValue(forKey: "localPath")
            }
            raw["speech"] = dict
        } else {
            raw.removeValue(forKey: "speech")
        }

        if let llm = settings.llm {
            var dict = (raw["llm"] as? [String: Any]) ?? [:]
            dict["name"] = llm.name
            dict["sha256"] = llm.sha256
            dict["size"] = llm.size
            if let engine = llm.engine {
                dict["engine"] = engine
            }
            if let contextLength = llm.contextLength {
                dict["contextLength"] = contextLength
            }
            if let port = llm.port {
                dict["port"] = port
            }
            if let localPath = llm.localPath {
                dict["localPath"] = localPath
            } else {
                dict.removeValue(forKey: "localPath")
            }
            raw["llm"] = dict
        } else {
            raw.removeValue(forKey: "llm")
        }

        if let tts = settings.tts {
            var dict = (raw["tts"] as? [String: Any]) ?? [:]
            dict["name"] = tts.name
            dict["sha256"] = tts.sha256
            dict["size"] = tts.size
            if let files = tts.files {
                dict["files"] = files.map { file in
                    [
                        "path": file.path,
                        "sha256": file.sha256,
                        "size": file.size,
                    ] as [String: Any]
                }
            }
            if let voice = tts.voice {
                dict["voice"] = voice
            }
            if let sampleRate = tts.sampleRate {
                dict["sampleRate"] = sampleRate
            }
            if let localPath = tts.localPath {
                dict["localPath"] = localPath
            } else {
                dict.removeValue(forKey: "localPath")
            }
            raw["tts"] = dict
        } else {
            raw.removeValue(forKey: "tts")
        }
    }
}
