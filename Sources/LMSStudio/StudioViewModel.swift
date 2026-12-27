import AppKit
import Foundation
import LMSStudioCore
import Observation
import UniformTypeIdentifiers

enum StudioTab: String, CaseIterable, Identifiable {
    case models = "Models"
    case memory = "Memory"
    case apps = "Apps"

    var id: String { rawValue }
}

@MainActor
@Observable
final class StudioViewModel {
    var selectedTab: StudioTab = .models

    // Persistent settings
    var settings: StudioSettings
    var memoryLimitGB: Double
    var idleSeconds: UInt64

    // Live service state
    var serviceStatus: ServiceStatus?
    var isServiceConnected: Bool = false
    var lastStatusMessage: String?

    // Catalog & suite state
    var catalog: CatalogDocument = CatalogStore.offlineFallback
    var isCatalogOffline: Bool = false
    var isLoadingCatalog: Bool = false
    var installedAppURLs: [String: URL] = [:]

    // UI transient state
    var catalogSheetCapability: ModelCapability?
    var errorBanner: String?
    var infoBanner: String?

    let physicalMemoryBytes: UInt64
    let memoryRangeBytes: ClosedRange<UInt64>
    let idleTimeoutOptions: [UInt64] = [60, 300, 900, 1800, 0]

    private let settingsStore: SettingsStore
    private let serviceClient: ServiceClient
    private let catalogStore: CatalogStore
    private let appDetector: AppDetector
    private var pollingTask: Task<Void, Never>?

    init(
        settingsStore: SettingsStore = SettingsStore(),
        serviceClient: ServiceClient = ServiceClient(),
        catalogStore: CatalogStore = CatalogStore(),
        appDetector: AppDetector = AppDetector()
    ) {
        self.settingsStore = settingsStore
        self.serviceClient = serviceClient
        self.catalogStore = catalogStore
        self.appDetector = appDetector

        let physical = ProcessInfo.processInfo.physicalMemory
        self.physicalMemoryBytes = physical
        self.memoryRangeBytes = StudioSettings.defaultMemoryRange(physicalMemory: physical)

        let loaded = (try? settingsStore.load()) ?? StudioSettings()
        self.settings = loaded
        self.memoryLimitGB = Double(loaded.memoryLimitBytes) / 1_073_741_824.0
        self.idleSeconds = loaded.idleSeconds
    }

    var usedBytes: UInt64 {
        serviceStatus?.used ?? 0
    }

    var activeLimitBytes: UInt64 {
        serviceStatus?.limit ?? settings.memoryLimitBytes
    }

    var usedFraction: Double {
        guard activeLimitBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(activeLimitBytes)))
    }

    var pressureLabel: String {
        guard isServiceConnected else { return "Service Offline" }
        let raw = serviceStatus?.pressure ?? "normal"
        return raw.capitalized
    }

    func start() {
        refreshInstalledApps()
        Task { await refreshCatalog() }
        Task { await pollServiceOnce() }

        guard pollingTask == nil else { return }
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { break }
                await self?.pollServiceOnce()
            }
        }
    }

    func stop() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func refreshInstalledApps() {
        var found: [String: URL] = [:]
        for app in CatalogStore.suiteApps {
            if let url = appDetector.installedURL(for: app) {
                found[app.id] = url
            }
        }
        installedAppURLs = found
    }

    func refreshCatalog() async {
        isLoadingCatalog = true
        let result = await catalogStore.fetch()
        catalog = result.document
        isCatalogOffline = result.isOffline
        isLoadingCatalog = false
    }

    func pollServiceOnce() async {
        do {
            let status = try await serviceClient.status()
            serviceStatus = status
            isServiceConnected = true
            lastStatusMessage = nil
        } catch ServiceClientError.notRunning {
            serviceStatus = nil
            isServiceConnected = false
            lastStatusMessage = "model-service not running"
        } catch {
            serviceStatus = nil
            isServiceConnected = false
            lastStatusMessage = error.localizedDescription
        }
    }

    func commitMemoryLimit(gb: Double) {
        let rawBytes = UInt64(max(0, gb) * 1_073_741_824.0)
        let clamped = min(max(rawBytes, memoryRangeBytes.lowerBound), memoryRangeBytes.upperBound)
        memoryLimitGB = Double(clamped) / 1_073_741_824.0
        do {
            settings = try settingsStore.update { current in
                current.memoryLimitBytes = clamped
            }
            errorBanner = nil
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func commitIdleTimeout(_ seconds: UInt64) {
        idleSeconds = seconds
        do {
            settings = try settingsStore.update { current in
                current.idleSeconds = seconds
            }
            errorBanner = nil
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func selectCatalogModel(_ model: CatalogModel, for capability: ModelCapability) {
        do {
            settings = try settingsStore.update { current in
                switch capability {
                case .llm:
                    current.llm = LLMSlot(
                        name: model.displayFileName,
                        sha256: model.sha256,
                        size: model.bytes,
                        engine: "llama-server",
                        contextLength: current.llm?.contextLength ?? 8192,
                        port: current.llm?.port ?? 0,
                        localPath: nil
                    )
                case .stt:
                    current.speech = SpeechSlot(
                        name: model.displayFileName,
                        sha256: model.sha256,
                        size: model.bytes,
                        language: model.languages.count == 1 ? model.languages.first : current.speech?.language,
                        localPath: nil
                    )
                case .tts:
                    current.tts = TTSSlot(
                        name: model.displayFileName,
                        sha256: model.sha256,
                        size: model.bytes,
                        files: nil,
                        voice: current.tts?.voice ?? "af_heart",
                        sampleRate: current.tts?.sampleRate ?? 24_000,
                        localPath: nil
                    )
                }
            }
            catalogSheetCapability = nil
            infoBanner = "Selected \(model.name) for \(capability.title)."
            errorBanner = nil
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func chooseLocalModelFile(for capability: ModelCapability) {
        let panel = NSOpenPanel()
        panel.title = "Select Local \(capability.title) Model"
        panel.message = "Choose a .gguf, .onnx, or .bin model file to use with LMS Studio."
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [
            UTType(filenameExtension: "gguf") ?? .data,
            UTType(filenameExtension: "onnx") ?? .data,
            UTType(filenameExtension: "bin") ?? .data,
        ]
        panel.allowsOtherFileTypes = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let filePath = url.path(percentEncoded: false)
        let fileName = url.lastPathComponent
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: filePath)[.size] as? UInt64) ?? 0

        do {
            settings = try settingsStore.update { current in
                switch capability {
                case .llm:
                    current.llm = LLMSlot(
                        name: fileName,
                        sha256: "",
                        size: fileSize,
                        engine: current.llm?.engine ?? "llama-server",
                        contextLength: current.llm?.contextLength ?? 8192,
                        port: current.llm?.port ?? 0,
                        localPath: filePath
                    )
                case .stt:
                    current.speech = SpeechSlot(
                        name: fileName,
                        sha256: "",
                        size: fileSize,
                        language: current.speech?.language,
                        localPath: filePath
                    )
                case .tts:
                    current.tts = TTSSlot(
                        name: fileName,
                        sha256: "",
                        size: fileSize,
                        files: nil,
                        voice: current.tts?.voice ?? "af_heart",
                        sampleRate: current.tts?.sampleRate ?? 24_000,
                        localPath: filePath
                    )
                }
            }
            infoBanner = "Using local file \(fileName) for \(capability.title)."
            errorBanner = nil
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func sleepAll() async {
        guard isServiceConnected else {
            infoBanner = "Start model-service to sleep loaded models."
            return
        }
        do {
            let count = try await serviceClient.sleepAll()
            infoBanner = count == 0
                ? "No idle models needed to sleep."
                : "Requested \(count) idle model\(count == 1 ? "" : "s") to sleep."
            errorBanner = nil
            await pollServiceOnce()
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func sleep(app: String) async {
        guard isServiceConnected else { return }
        do {
            _ = try await serviceClient.sleep(app: app)
            await pollServiceOnce()
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func openApp(_ app: SuiteApp) {
        if let url = installedAppURLs[app.id] {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        } else if let githubURL = app.githubURL {
            NSWorkspace.shared.open(githubURL)
        }
    }
}
