import LMSStudioCore
import SwiftUI

struct ModelsTabView: View {
    let viewModel: StudioViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Shared Models")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(BrandTheme.ink)
                        Text("One model per capability shared across every pocket-distro app. Local files are always welcome.")
                            .font(.system(size: 12))
                            .foregroundStyle(BrandTheme.secondaryInk)
                    }
                    Spacer()
                    if viewModel.isCatalogOffline {
                        CapabilityPill(text: "OFFLINE CATALOG")
                    }
                }
                .padding(.bottom, 2)

                modelCard(
                    capability: .llm,
                    title: "LLM",
                    subtitle: "Language model for chat, summaries & notes",
                    modelName: viewModel.settings.llm?.name,
                    sizeBytes: viewModel.settings.llm?.size,
                    metaBadge: viewModel.settings.llm?.engine ?? "llama-server",
                    localPath: viewModel.settings.llm?.localPath,
                    icon: "text.bubble"
                )

                modelCard(
                    capability: .stt,
                    title: "Speech (STT)",
                    subtitle: "Voice dictation & meeting transcription",
                    modelName: viewModel.settings.speech?.name,
                    sizeBytes: viewModel.settings.speech?.size,
                    metaBadge: viewModel.settings.speech?.language.map { $0.uppercased() } ?? "AUTO",
                    localPath: viewModel.settings.speech?.localPath,
                    icon: "waveform"
                )

                modelCard(
                    capability: .tts,
                    title: "Text-to-Speech (TTS)",
                    subtitle: "Local voice synthesis & narration",
                    modelName: viewModel.settings.tts?.name,
                    sizeBytes: viewModel.settings.tts?.size,
                    metaBadge: viewModel.settings.tts?.voice ?? "af_heart",
                    localPath: viewModel.settings.tts?.localPath,
                    icon: "speaker.wave.2"
                )
            }
            .padding(18)
        }
    }

    private func modelCard(
        capability: ModelCapability,
        title: String,
        subtitle: String,
        modelName: String?,
        sizeBytes: UInt64?,
        metaBadge: String,
        localPath: String?,
        icon: String
    ) -> some View {
        StudioCard {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(BrandTheme.cobalt.opacity(0.09))
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(BrandTheme.cobalt)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text(title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(BrandTheme.ink)
                        CapabilityPill(text: capability.shortBadge, highlighted: modelName != nil)
                        if localPath != nil {
                            CapabilityPill(text: "LOCAL FILE")
                        }
                    }

                    if let modelName {
                        Text(modelName)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(BrandTheme.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(BrandTheme.secondaryInk)
                    }

                    HStack(spacing: 10) {
                        if let sizeBytes, sizeBytes > 0 {
                            Text(LMSFormat.bytes(sizeBytes))
                                .font(.system(size: 11, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(BrandTheme.secondaryInk)
                        }
                        if modelName != nil {
                            Text(metaBadge)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(BrandTheme.secondaryInk)
                        } else {
                            Text("Not configured")
                                .font(.system(size: 11))
                                .foregroundStyle(BrandTheme.secondaryInk)
                        }
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 6) {
                    Button("Catalog…") {
                        viewModel.catalogSheetCapability = capability
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.cobalt)
                    .controlSize(.small)

                    Button("Local File…") {
                        viewModel.chooseLocalModelFile(for: capability)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }
}

struct CatalogPickerSheet: View {
    let capability: ModelCapability
    let viewModel: StudioViewModel
    @Environment(\.dismiss) private var dismiss

    private var models: [CatalogModel] {
        viewModel.catalog.models(for: capability)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose \(capability.title)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.ink)
                    Text(viewModel.isCatalogOffline ? "Showing built-in offline catalog" : "From pocket.dhruvbhavsar.in/catalog.json")
                        .font(.system(size: 11.5))
                        .foregroundStyle(BrandTheme.secondaryInk)
                }
                Spacer()
                Button("Close") {
                    dismiss()
                }
                .controlSize(.small)
            }
            .padding(16)
            .background(BrandTheme.surface)

            Divider().overlay(BrandTheme.hairline)

            ScrollView {
                VStack(spacing: 10) {
                    if models.isEmpty {
                        StudioCard {
                            VStack(spacing: 8) {
                                Text("No catalog models listed for \(capability.title) yet.")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(BrandTheme.ink)
                                Button("Choose Local File…") {
                                    dismiss()
                                    viewModel.chooseLocalModelFile(for: capability)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                    } else {
                        ForEach(models) { model in
                            StudioCard {
                                HStack(alignment: .top, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(model.name)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(BrandTheme.ink)
                                            CapabilityPill(text: model.format.uppercased(), highlighted: true)
                                            if let quant = model.quantization {
                                                CapabilityPill(text: quant)
                                            }
                                        }
                                        if let notes = model.notes {
                                            Text(notes)
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(BrandTheme.secondaryInk)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        HStack(spacing: 10) {
                                            Text(LMSFormat.bytes(model.bytes))
                                                .font(.system(size: 11, design: .monospaced))
                                                .monospacedDigit()
                                                .foregroundStyle(BrandTheme.secondaryInk)
                                            if let license = model.license {
                                                Text(license)
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(BrandTheme.secondaryInk)
                                            }
                                            if !model.languages.isEmpty {
                                                Text(model.languages.prefix(4).joined(separator: ", "))
                                                    .font(.system(size: 11, design: .monospaced))
                                                    .foregroundStyle(BrandTheme.secondaryInk)
                                            }
                                        }
                                    }
                                    Spacer()
                                    Button("Select") {
                                        viewModel.selectCatalogModel(model, for: capability)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(BrandTheme.cobalt)
                                    .controlSize(.small)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(BrandTheme.canvas)

            Divider().overlay(BrandTheme.hairline)

            HStack {
                Button("Use Local File Instead…") {
                    dismiss()
                    viewModel.chooseLocalModelFile(for: capability)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Spacer()
                Button {
                    Task { await viewModel.refreshCatalog() }
                } label: {
                    if viewModel.isLoadingCatalog {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(BrandTheme.cobalt)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(BrandTheme.surface)
        }
        .frame(width: 560, height: 400)
    }
}
