import Foundation
import LMSStudioCore
import Testing

@Suite("SettingsStore")
struct SettingsStoreTests {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appending(path: "lms-studio-settings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Atomic round-trip preserves unknown top-level and nested fields")
    func atomicRoundTripPreservesUnknownFields() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = SettingsStore(folderURL: dir)
        let initialJSON: [String: Any] = [
            "memoryLimitBytes": 6_442_450_944,
            "idleSeconds": 180,
            "futureTopLevelFlag": true,
            "customTelemetry": ["mode": "off"],
            "speech": [
                "name": "parakeet.gguf",
                "sha256": "abc123",
                "size": 700_000_000,
                "language": "en",
                "futureSpeechOption": "keep-me",
            ],
        ]
        let data = try JSONSerialization.data(withJSONObject: initialJSON, options: [.prettyPrinted])
        try data.write(to: store.settingsURL)

        let updated = try store.update { settings in
            settings.memoryLimitBytes = 8_589_934_592
            settings.idleSeconds = 300
            settings.llm = LLMSlot(
                name: "Qwen3-4B-Q4_K_M.gguf",
                sha256: "deadbeef",
                size: 2_497_280_256,
                engine: "llama-server",
                contextLength: 8192,
                port: 0
            )
            settings.tts = TTSSlot(
                name: "kokoro-v1.0-int8.onnx",
                sha256: "cafebabe",
                size: 92_000_000,
                files: [
                    ModelFileEntry(path: "model.onnx", sha256: "111", size: 88_000_000),
                    ModelFileEntry(path: "voices.bin", sha256: "222", size: 4_000_000),
                ],
                voice: "af_heart",
                sampleRate: 24_000
            )
        }

        // Verify temp file was atomically renamed away and lock file exists.
        #expect(!FileManager.default.fileExists(atPath: store.tempURL.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: store.lockURL.path(percentEncoded: false)))

        // Verify typed round-trip.
        let reloaded = try store.load()
        #expect(reloaded == updated)
        #expect(reloaded.memoryLimitBytes == 8_589_934_592)
        #expect(reloaded.idleSeconds == 300)
        #expect(reloaded.speech?.name == "parakeet.gguf")
        #expect(reloaded.llm?.name == "Qwen3-4B-Q4_K_M.gguf")
        #expect(reloaded.tts?.files?.count == 2)
        #expect(reloaded.tts?.voice == "af_heart")

        // Verify unknown fields survived verbatim.
        let raw = try store.readRawDictionary()
        #expect(raw["futureTopLevelFlag"] as? Bool == true)
        #expect((raw["customTelemetry"] as? [String: String])?["mode"] == "off")
        #expect((raw["speech"] as? [String: Any])?["futureSpeechOption"] as? String == "keep-me")
    }

    @Test("Missing settings.json returns sensible defaults")
    func missingFileReturnsDefaults() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = SettingsStore(folderURL: dir)
        let settings = try store.load()
        #expect(settings.idleSeconds == StudioSettings.defaultIdleSeconds)
        #expect(settings.speech == nil)
        #expect(settings.llm == nil)
        #expect(settings.tts == nil)
        #expect(settings.memoryLimitBytes > 0)
    }

    @Test("Local file path round-trips cleanly on speech, llm, and tts slots")
    func localFilePathRoundTrip() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = SettingsStore(folderURL: dir)
        try store.update { settings in
            settings.llm = LLMSlot(name: "my-local.gguf", size: 1234, localPath: "/tmp/my-local.gguf")
            settings.speech = SpeechSlot(name: "my-stt.bin", size: 5678, localPath: "/tmp/my-stt.bin")
            settings.tts = TTSSlot(name: "my-tts.onnx", size: 9012, localPath: "/tmp/my-tts.onnx")
        }

        let reloaded = try store.load()
        #expect(reloaded.llm?.localPath == "/tmp/my-local.gguf")
        #expect(reloaded.speech?.localPath == "/tmp/my-stt.bin")
        #expect(reloaded.tts?.localPath == "/tmp/my-tts.onnx")
    }
}
