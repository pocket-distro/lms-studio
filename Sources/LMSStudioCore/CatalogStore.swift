import Foundation

public enum ModelCapability: String, Codable, CaseIterable, Identifiable, Sendable {
    case llm
    case stt
    case tts

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .llm: return "LLM"
        case .stt: return "Speech (STT)"
        case .tts: return "Text-to-Speech (TTS)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .llm: return "LLM"
        case .stt: return "STT"
        case .tts: return "TTS"
        }
    }
}

public struct CatalogModel: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var slot: String
    public var name: String
    public var task: String
    public var format: String
    public var quantization: String?
    public var repo: String?
    public var commit: String?
    public var path: String?
    public var url: String?
    public var bytes: UInt64
    public var sha256: String
    public var license: String?
    public var licenseUrl: String?
    public var languages: [String]
    public var usedBy: [String]
    public var notes: String?

    public init(
        id: String,
        slot: String,
        name: String,
        task: String,
        format: String,
        quantization: String? = nil,
        repo: String? = nil,
        commit: String? = nil,
        path: String? = nil,
        url: String? = nil,
        bytes: UInt64,
        sha256: String,
        license: String? = nil,
        licenseUrl: String? = nil,
        languages: [String] = [],
        usedBy: [String] = [],
        notes: String? = nil
    ) {
        self.id = id
        self.slot = slot
        self.name = name
        self.task = task
        self.format = format
        self.quantization = quantization
        self.repo = repo
        self.commit = commit
        self.path = path
        self.url = url
        self.bytes = bytes
        self.sha256 = sha256
        self.license = license
        self.licenseUrl = licenseUrl
        self.languages = languages
        self.usedBy = usedBy
        self.notes = notes
    }

    public var capability: ModelCapability? {
        switch task.lowercased() {
        case "speech-to-text", "stt", "asr":
            return .stt
        case "text-generation", "llm", "chat":
            return .llm
        case "text-to-speech", "tts", "speech-synthesis":
            return .tts
        default:
            if slot.hasPrefix("speech") { return .stt }
            if slot.hasPrefix("llm") { return .llm }
            if slot.hasPrefix("tts") { return .tts }
            return nil
        }
    }

    public var displayFileName: String {
        if let path, !path.isEmpty {
            return (path as NSString).lastPathComponent
        }
        return name
    }
}

public struct CatalogDocument: Codable, Equatable, Sendable {
    public var schemaVersion: String
    public var updatedAt: String
    public var targetHardware: String?
    public var hostingCostMonthlyUsd: Double?
    public var models: [CatalogModel]

    public init(
        schemaVersion: String = "1.0.0",
        updatedAt: String = "2026-12-25T12:24:55Z",
        targetHardware: String? = "16 GB Apple Silicon Mac",
        hostingCostMonthlyUsd: Double? = 0,
        models: [CatalogModel]
    ) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.targetHardware = targetHardware
        self.hostingCostMonthlyUsd = hostingCostMonthlyUsd
        self.models = models
    }

    public func models(for capability: ModelCapability) -> [CatalogModel] {
        models.filter { $0.capability == capability }
    }
}

public struct SuiteApp: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var repo: String
    public var summary: String
    public var wave: Int
    public var capabilities: [ModelCapability]
    public var bundleIdentifiers: [String]
    public var appBundleNames: [String]
    public var directModeNote: String?

    public var githubURL: URL? {
        URL(string: "https://github.com/pocket-distro/\(repo)")
    }

    public init(
        id: String,
        name: String,
        repo: String,
        summary: String,
        wave: Int,
        capabilities: [ModelCapability],
        bundleIdentifiers: [String] = [],
        appBundleNames: [String] = [],
        directModeNote: String? = nil
    ) {
        self.id = id
        self.name = name
        self.repo = repo
        self.summary = summary
        self.wave = wave
        self.capabilities = capabilities
        self.bundleIdentifiers = bundleIdentifiers
        self.appBundleNames = appBundleNames
        self.directModeNote = directModeNote
    }
}

public struct CatalogStore: Sendable {
    public static let defaultCatalogURL = URL(string: "https://pocket.dhruvbhavsar.in/catalog.json")!

    public let catalogURL: URL
    private let session: URLSession

    public init(
        catalogURL: URL = CatalogStore.defaultCatalogURL,
        session: URLSession = .shared
    ) {
        self.catalogURL = catalogURL
        self.session = session
    }

    public static func decode(_ data: Data) throws -> CatalogDocument {
        try JSONDecoder().decode(CatalogDocument.self, from: data)
    }

    /// Fetches the live catalog and merges curated fallback TTS models if the remote catalog
    /// hasn't published a TTS entry yet. Returns `offlineFallback` if unreachable.
    public func fetch() async -> (document: CatalogDocument, isOffline: Bool) {
        var request = URLRequest(url: catalogURL)
        request.timeoutInterval = 8
        request.cachePolicy = .reloadRevalidatingCacheData

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return (Self.offlineFallback, true)
            }
            var doc = try Self.decode(data)
            if doc.models(for: .tts).isEmpty {
                doc.models.append(contentsOf: Self.curatedTTSFallbackModels)
            }
            return (doc, false)
        } catch {
            return (Self.offlineFallback, true)
        }
    }

    public static let curatedTTSFallbackModels: [CatalogModel] = [
        CatalogModel(
            id: "kokoro-v1.0-int8-onnx",
            slot: "tts-default",
            name: "Kokoro 82M v1.0 (INT8 ONNX)",
            task: "text-to-speech",
            format: "onnx",
            quantization: "INT8",
            path: "kokoro-v1.0-int8.onnx",
            bytes: 92_000_000,
            sha256: "",
            license: "Apache-2.0",
            languages: ["en", "multilingual"],
            usedBy: ["lms-studio", "lms-skyfall"],
            notes: "Lightweight curated TTS recommendation (~92 MB) for fast local Apple Silicon voice synthesis."
        ),
        CatalogModel(
            id: "piper-en-us-lessac-medium",
            slot: "tts-fast",
            name: "Piper Lessac Medium (ONNX)",
            task: "text-to-speech",
            format: "onnx",
            quantization: "FP16",
            path: "en_US-lessac-medium.onnx",
            bytes: 63_000_000,
            sha256: "",
            license: "MIT",
            languages: ["en", "hi", "multilingual"],
            usedBy: ["lms-studio"],
            notes: "Compact offline voice synthesis (~63 MB) with broad language pack support."
        ),
    ]

    public static let offlineFallback = CatalogDocument(
        schemaVersion: "1.0.0",
        updatedAt: "2026-12-25T12:24:55Z",
        targetHardware: "16 GB Apple Silicon Mac",
        hostingCostMonthlyUsd: 0,
        models: [
            CatalogModel(
                id: "parakeet-unified-en-0.6b-q8_0",
                slot: "speech-fast-en",
                name: "Parakeet Unified English 0.6B (Q8_0)",
                task: "speech-to-text",
                format: "gguf",
                quantization: "Q8_0",
                repo: "handy-computer/parakeet-unified-en-0.6b-gguf",
                commit: "843b1b175ace04f5a89d379c79e2518c0d065b25",
                path: "parakeet-unified-en-0.6b-Q8_0.gguf",
                url: "https://huggingface.co/handy-computer/parakeet-unified-en-0.6b-gguf/resolve/843b1b175ace04f5a89d379c79e2518c0d065b25/parakeet-unified-en-0.6b-Q8_0.gguf",
                bytes: 731_357_568,
                sha256: "4b50b6dd862bf6e346929aaf4f5eaacec003bfa3f56462d6c874b41ef2f38795",
                license: "NVIDIA Open Model License",
                languages: ["en"],
                usedBy: ["lms-hex-rust", "lms-skyfall"],
                notes: "Default fast English dictation model matching hex-rust."
            ),
            CatalogModel(
                id: "whisper-large-v3-turbo-q5_0",
                slot: "speech-multilingual",
                name: "Whisper Large v3 Turbo (Q5_0)",
                task: "speech-to-text",
                format: "ggml",
                quantization: "Q5_0",
                repo: "ggerganov/whisper.cpp",
                commit: "5359861c739e955e79d9a303bcbc70fb988958b1",
                path: "ggml-large-v3-turbo-q5_0.bin",
                url: "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-large-v3-turbo-q5_0.bin",
                bytes: 574_041_195,
                sha256: "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2",
                license: "MIT",
                languages: ["hi", "bn", "ta", "te", "mr", "en", "multilingual"],
                usedBy: ["lms-hex-rust", "lms-skyfall"],
                notes: "Multilingual ASR covering Hindi, Indian languages, and 90+ global languages."
            ),
            CatalogModel(
                id: "qwen3-4b-q4_k_m",
                slot: "llm-daily-driver",
                name: "Qwen3 4B (Q4_K_M)",
                task: "text-generation",
                format: "gguf",
                quantization: "Q4_K_M",
                repo: "Qwen/Qwen3-4B-GGUF",
                commit: "bc640142c66e1fdd12af0bd68f40445458f3869b",
                path: "Qwen3-4B-Q4_K_M.gguf",
                url: "https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/bc640142c66e1fdd12af0bd68f40445458f3869b/Qwen3-4B-Q4_K_M.gguf",
                bytes: 2_497_280_256,
                sha256: "7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5",
                license: "Apache-2.0",
                languages: ["multilingual"],
                usedBy: ["lms-jan", "lms-hex-rust"],
                notes: "16 GB Mac daily-driver local LLM (~2.50 GB) for chat, summarization, and meeting notes."
            ),
            CatalogModel(
                id: "gemma-4-e2b-skyfall-coreai-4k",
                slot: "direct-mode-app",
                name: "Gemma 4 E2B Skyfall (Core AI, 4k)",
                task: "desktop-agent",
                format: "litertlm",
                quantization: "LiteRT-LM (4k)",
                repo: "KamilPyc/gemma-4-E2B-skyfall-coreai",
                commit: "3b011f7cc4efee7ea2b7d17cc629ec04f8060104",
                path: "gemma-4-E2B-skyfall_coreai_4k.litertlm",
                url: "https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai/resolve/3b011f7cc4efee7ea2b7d17cc629ec04f8060104/gemma-4-E2B-skyfall_coreai_4k.litertlm",
                bytes: 3_193_123_456,
                sha256: "205e18aeb786ebbc435af080a42545948f90e974969baae90482993c3fc57278",
                license: "Apache-2.0",
                languages: ["en"],
                usedBy: ["lms-skyfall"],
                notes: "Direct-mode Skyfall Core AI model (.litertlm) governed by the shared RAM ceiling."
            ),
        ] + curatedTTSFallbackModels
    )

    /// Top 10 `pocket-distro` suite apps across Waves 1–3.
    public static let suiteApps: [SuiteApp] = [
        // Wave 1 — Flagship daily drivers
        SuiteApp(
            id: "lms-hex-rust",
            name: "Hex",
            repo: "lms-hex-rust",
            summary: "Local voice dictation & meeting notes",
            wave: 1,
            capabilities: [.stt, .llm],
            bundleIdentifiers: ["com.pocketdistro.hex", "com.hex.app"],
            appBundleNames: ["Hex.app", "LMS Hex.app"]
        ),
        SuiteApp(
            id: "lms-skyfall",
            name: "Skyfall",
            repo: "lms-skyfall",
            summary: "Desktop assistant with voice & Direct-mode Gemma",
            wave: 1,
            capabilities: [.stt, .llm, .tts],
            bundleIdentifiers: ["com.pocketdistro.skyfall", "com.skyfall.app"],
            appBundleNames: ["Skyfall.app", "LMS Skyfall.app"],
            directModeNote: "Direct LLM"
        ),
        SuiteApp(
            id: "lms-jan",
            name: "Jan",
            repo: "lms-jan",
            summary: "Private local chat & workspace",
            wave: 1,
            capabilities: [.llm],
            bundleIdentifiers: ["jan.ai.app", "com.pocketdistro.jan"],
            appBundleNames: ["Jan.app", "LMS Jan.app"]
        ),
        // Wave 2 — Knowledge & productivity
        SuiteApp(
            id: "lms-notes",
            name: "Pocket Notes",
            repo: "lms-notes",
            summary: "Audio memos transcribed & summarized locally",
            wave: 2,
            capabilities: [.stt, .llm],
            bundleIdentifiers: ["com.pocketdistro.notes"],
            appBundleNames: ["Pocket Notes.app"]
        ),
        SuiteApp(
            id: "lms-reader",
            name: "Pocket Reader",
            repo: "lms-reader",
            summary: "Read articles & PDFs aloud with local voices",
            wave: 2,
            capabilities: [.tts, .llm],
            bundleIdentifiers: ["com.pocketdistro.reader"],
            appBundleNames: ["Pocket Reader.app"]
        ),
        SuiteApp(
            id: "lms-translate",
            name: "Pocket Translate",
            repo: "lms-translate",
            summary: "Offline live speech & text translation",
            wave: 2,
            capabilities: [.stt, .llm, .tts],
            bundleIdentifiers: ["com.pocketdistro.translate"],
            appBundleNames: ["Pocket Translate.app"]
        ),
        // Wave 3 — Creative, coding & automation
        SuiteApp(
            id: "lms-code",
            name: "Pocket Code",
            repo: "lms-code",
            summary: "Lightweight local coding companion",
            wave: 3,
            capabilities: [.llm],
            bundleIdentifiers: ["com.pocketdistro.code"],
            appBundleNames: ["Pocket Code.app"]
        ),
        SuiteApp(
            id: "lms-pod",
            name: "Pocket Pod",
            repo: "lms-pod",
            summary: "Podcast transcription & chapter highlights",
            wave: 3,
            capabilities: [.stt, .llm],
            bundleIdentifiers: ["com.pocketdistro.pod"],
            appBundleNames: ["Pocket Pod.app"]
        ),
        SuiteApp(
            id: "lms-narrate",
            name: "Pocket Narrate",
            repo: "lms-narrate",
            summary: "Script-to-audio studio for drafts & decks",
            wave: 3,
            capabilities: [.tts],
            bundleIdentifiers: ["com.pocketdistro.narrate"],
            appBundleNames: ["Pocket Narrate.app"]
        ),
        SuiteApp(
            id: "lms-shell",
            name: "Pocket Shell",
            repo: "lms-shell",
            summary: "Voice-driven terminal & quick macOS actions",
            wave: 3,
            capabilities: [.stt, .llm],
            bundleIdentifiers: ["com.pocketdistro.shell"],
            appBundleNames: ["Pocket Shell.app"]
        ),
    ]
}
