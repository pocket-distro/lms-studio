# LMS Studio

Central native macOS control panel for **pocket-distro** and **lms-core**.

LMS Studio gives users one lightweight SwiftUI menu-bar app and compact 3-tab window (`680×500`) to manage shared **LLM**, **Speech (STT)**, and **Text-to-Speech (TTS)** models under a single unified RAM ceiling — without Electron or Tauri overhead.

## What's Inside

- **`LMSStudioCore`** (Swift library, testable without UI)
  - `SettingsStore`: atomically reads/writes `~/Library/Application Support/LocalModelService/settings.json` using `settings.lock` + `settings.json.new` → rename, preserving unknown fields across `memoryLimitBytes`, `idleSeconds`, `speech`, `llm`, and `tts`.
  - `ServiceClient`: lightweight POSIX Unix domain socket JSONL client speaking protocol v1 to `~/Library/Application Support/LocalModelService/service.sock` (`status`, `sleepAll`, `sleep`), gracefully handling when `model-service` is not running.
  - `CatalogStore`: fetches `https://pocket.dhruvbhavsar.in/catalog.json` with graceful offline fallback, plus the Top 10 `pocket-distro` suite directory.
  - `AppDetector`: checks `/Applications` and `~/Applications` to show which suite apps are installed locally.
- **`LMSStudio`** (SwiftUI macOS 14+ app)
  - `MenuBarExtra` popover with live RAM readout, **Sleep All**, and **Open Studio**.
  - **Models** tab: pick active shared **LLM**, **Speech (STT)**, and **Text-to-Speech (TTS)** from the catalog or any local `.gguf` / `.onnx` / `.bin` file via `NSOpenPanel`.
  - **Memory** tab: single RAM ceiling slider (`4 GB` to `75%` of physical RAM), live loaded/sleeping leases, idle timeout picker, and 1-click **Sleep All**.
  - **Apps** tab: Top 10 `pocket-distro` suite directory across Waves 1–3 with capabilities (`LLM` / `STT` / `TTS`), local install detection, and GitHub links.
- **`LMSStudioCoreTests`**: unit tests covering atomic `settings.json` round-trips, unknown-field preservation, `catalog.json` decoding, and `ServiceClient` JSONL protocol + UDS behavior.

## Requirements

- macOS 14 (Sonoma) or newer
- Apple Silicon recommended
- Swift 6.0+

## Build & Test

```bash
swift build
swift test
swift run LMSStudio
```

## License

MIT — see [LICENSE](LICENSE).
