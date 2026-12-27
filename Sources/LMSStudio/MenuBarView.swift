import LMSStudioCore
import SwiftUI

struct MenuBarView: View {
    let viewModel: StudioViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HalftoneGridMark(size: 18)
                Text("LMS Studio")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(BrandTheme.ink)
                Spacer()
                HStack(spacing: 5) {
                    StatusDot(color: viewModel.isServiceConnected ? BrandTheme.activeGreen : BrandTheme.sleepGray)
                    Text(viewModel.isServiceConnected ? "Live" : "Offline")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(BrandTheme.secondaryInk)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Shared Memory")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.secondaryInk)
                    Spacer()
                    Text("\(LMSFormat.bytes(viewModel.usedBytes)) / \(LMSFormat.bytes(viewModel.activeLimitBytes))")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(BrandTheme.ink)
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(BrandTheme.subtleFill)
                        Capsule()
                            .fill(BrandTheme.cobalt)
                            .frame(width: max(0, proxy.size.width * viewModel.usedFraction))
                    }
                }
                .frame(height: 6)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await viewModel.sleepAll() }
                } label: {
                    Label("Sleep All", systemImage: "moon.zzz")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!viewModel.isServiceConnected)

                Button {
                    openWindow(id: "studio")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Text("Open Studio")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandTheme.cobalt)
                .controlSize(.small)
            }

            Divider().overlay(BrandTheme.hairline)

            HStack {
                Text("pocket-distro")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(BrandTheme.secondaryInk)
                Spacer()
                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(BrandTheme.secondaryInk)
            }
        }
        .padding(14)
        .frame(width: 260)
        .background(BrandTheme.surface)
        .onAppear {
            viewModel.start()
        }
    }
}
