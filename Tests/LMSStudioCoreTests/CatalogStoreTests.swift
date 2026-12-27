import Foundation
import LMSStudioCore
import Testing

@Suite("CatalogStore")
struct CatalogStoreTests {
    @Test("Decodes live pocket.dhruvbhavsar.in catalog.json schema")
    func decodesLiveCatalogSchema() throws {
        let json = """
        {
          "schemaVersion": "1.0.0",
          "updatedAt": "2026-12-25T12:24:55Z",
          "targetHardware": "16 GB Apple Silicon Mac",
          "hostingCostMonthlyUsd": 0,
          "models": [
            {
              "id": "parakeet-unified-en-0.6b-q8_0",
              "slot": "speech-fast-en",
              "name": "Parakeet Unified English 0.6B (Q8_0)",
              "task": "speech-to-text",
              "format": "gguf",
              "quantization": "Q8_0",
              "repo": "handy-computer/parakeet-unified-en-0.6b-gguf",
              "commit": "843b1b175ace04f5a89d379c79e2518c0d065b25",
              "path": "parakeet-unified-en-0.6b-Q8_0.gguf",
              "url": "https://huggingface.co/handy-computer/parakeet-unified-en-0.6b-gguf/resolve/843b1b175ace04f5a89d379c79e2518c0d065b25/parakeet-unified-en-0.6b-Q8_0.gguf",
              "bytes": 731357568,
              "sha256": "4b50b6dd862bf6e346929aaf4f5eaacec003bfa3f56462d6c874b41ef2f38795",
              "license": "NVIDIA Open Model License",
              "licenseUrl": "https://www.nvidia.com/en-us/agreements/enterprise-software/nvidia-open-model-license/",
              "languages": ["en"],
              "usedBy": ["lms-hex-rust", "lms-skyfall"],
              "notes": "Default fast English dictation model."
            },
            {
              "id": "qwen3-4b-q4_k_m",
              "slot": "llm-daily-driver",
              "name": "Qwen3 4B (Q4_K_M)",
              "task": "text-generation",
              "format": "gguf",
              "bytes": 2497280256,
              "sha256": "7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5",
              "languages": ["multilingual"],
              "usedBy": ["lms-jan"]
            },
            {
              "id": "kokoro-v1.0-int8",
              "slot": "tts-default",
              "name": "Kokoro 82M v1.0 (INT8)",
              "task": "text-to-speech",
              "format": "onnx",
              "bytes": 92000000,
              "sha256": "deadbeef",
              "languages": ["en"],
              "usedBy": ["lms-studio"]
            }
          ]
        }
        """

        let doc = try CatalogStore.decode(Data(json.utf8))
        #expect(doc.schemaVersion == "1.0.0")
        #expect(doc.models.count == 3)
        #expect(doc.models(for: .stt).count == 1)
        #expect(doc.models(for: .llm).count == 1)
        #expect(doc.models(for: .tts).count == 1)
        #expect(doc.models(for: .stt).first?.displayFileName == "parakeet-unified-en-0.6b-Q8_0.gguf")
    }

    @Test("Offline fallback provides LLM, STT, and TTS options")
    func offlineFallbackCoversAllCapabilities() {
        let fallback = CatalogStore.offlineFallback
        #expect(!fallback.models(for: .llm).isEmpty)
        #expect(!fallback.models(for: .stt).isEmpty)
        #expect(!fallback.models(for: .tts).isEmpty)
    }

    @Test("Top 10 suite apps cover Waves 1–3 with valid GitHub URLs")
    func suiteAppsComplete() {
        let apps = CatalogStore.suiteApps
        #expect(apps.count == 10)
        #expect(apps.filter { $0.wave == 1 }.count == 3)
        #expect(apps.filter { $0.wave == 2 }.count == 3)
        #expect(apps.filter { $0.wave == 3 }.count == 4)
        for app in apps {
            #expect(app.githubURL != nil)
            #expect(!app.capabilities.isEmpty)
        }
    }
}
