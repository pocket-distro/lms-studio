import LMSStudioCore
import SwiftUI

struct AppsTabView: View {
    let viewModel: StudioViewModel

    private let waves = [1, 2, 3]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("pocket-distro Suite")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(BrandTheme.ink)
                        Text("Top 10 apps sharing one model pool across Waves 1–3.")
                            .font(.system(size: 12))
                            .foregroundStyle(BrandTheme.secondaryInk)
                    }
                    Spacer()
                    Button("Rescan /Applications") {
                        viewModel.refreshInstalledApps()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                ForEach(waves, id: \.self) { wave in
                    let waveApps = CatalogStore.suiteApps.filter { $0.wave == wave }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(waveHeading(wave))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(BrandTheme.secondaryInk)
                            .textCase(.uppercase)

                        StudioCard {
                            VStack(spacing: 0) {
                                ForEach(Array(waveApps.enumerated()), id: \.element.id) { idx, app in
                                    appRow(app)
                                    if idx < waveApps.count - 1 {
                                        Divider()
                                            .overlay(BrandTheme.hairline)
                                            .padding(.vertical, 8)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private func waveHeading(_ wave: Int) -> String {
        switch wave {
        case 1: return "Wave 1 · Core Daily Drivers"
        case 2: return "Wave 2 · Knowledge & Voice"
        default: return "Wave 3 · Coding, Audio & Automation"
        }
    }

    private func appRow(_ app: SuiteApp) -> some View {
        let isInstalled = viewModel.installedAppURLs[app.id] != nil

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(BrandTheme.ink)
                    ForEach(app.capabilities) { cap in
                        CapabilityPill(text: cap.shortBadge, highlighted: true)
                    }
                    if let note = app.directModeNote {
                        CapabilityPill(text: note)
                    }
                }
                Text(app.summary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(BrandTheme.secondaryInk)
            }

            Spacer()

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    StatusDot(color: isInstalled ? BrandTheme.activeGreen : BrandTheme.sleepGray, size: 6)
                    Text(isInstalled ? "Installed" : "GitHub")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(BrandTheme.secondaryInk)
                }

                Button(isInstalled ? "Open" : "Repo") {
                    viewModel.openApp(app)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
    }
}
