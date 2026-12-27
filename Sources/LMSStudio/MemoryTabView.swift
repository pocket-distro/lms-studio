import LMSStudioCore
import SwiftUI

struct MemoryTabView: View {
    @Bindable var viewModel: StudioViewModel

    private var minGB: Double {
        Double(viewModel.memoryRangeBytes.lowerBound) / 1_073_741_824.0
    }

    private var maxGB: Double {
        Double(viewModel.memoryRangeBytes.upperBound) / 1_073_741_824.0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                StudioCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Shared RAM Ceiling")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(BrandTheme.ink)
                                Text("Single unified budget across shared and Direct-mode models.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(BrandTheme.secondaryInk)
                            }
                            Spacer()
                            Button {
                                Task { await viewModel.sleepAll() }
                            } label: {
                                Label("Sleep All", systemImage: "moon.zzz")
                            }
                            .buttonStyle(.bordered)
                            .tint(BrandTheme.cobalt)
                            .controlSize(.small)
                            .disabled(!viewModel.isServiceConnected)
                        }

                        // Usage readout bar
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(LMSFormat.bytes(viewModel.usedBytes)) / \(LMSFormat.bytes(viewModel.activeLimitBytes)) used")
                                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(BrandTheme.ink)
                                Spacer()
                                Text("Pressure: \(viewModel.pressureLabel)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(BrandTheme.secondaryInk)
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(BrandTheme.subtleFill)
                                    Capsule()
                                        .fill(BrandTheme.cobalt)
                                        .frame(width: max(0, proxy.size.width * viewModel.usedFraction))
                                }
                            }
                            .frame(height: 8)
                        }

                        Divider().overlay(BrandTheme.hairline)

                        // Slider
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Ceiling")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(BrandTheme.secondaryInk)
                                Spacer()
                                Text(String(format: "%.1f GB", viewModel.memoryLimitGB))
                                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(BrandTheme.cobalt)
                            }

                            Slider(
                                value: $viewModel.memoryLimitGB,
                                in: minGB...maxGB,
                                step: 0.5
                            ) {
                                Text("RAM Ceiling")
                            } onEditingChanged: { editing in
                                if !editing {
                                    viewModel.commitMemoryLimit(gb: viewModel.memoryLimitGB)
                                }
                            }
                            .tint(BrandTheme.cobalt)

                            HStack {
                                Text(String(format: "%.0f GB min", minGB))
                                Spacer()
                                Text(String(format: "%.1f GB max (75%% of %@)", maxGB, LMSFormat.bytes(viewModel.physicalMemoryBytes)))
                            }
                            .font(.system(size: 10.5, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(BrandTheme.secondaryInk)
                        }

                        Divider().overlay(BrandTheme.hairline)

                        // Idle timeout picker
                        HStack {
                            Text("Auto-sleep idle models after")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(BrandTheme.ink)
                            Spacer()
                            Picker(
                                "Idle Timeout",
                                selection: Binding(
                                    get: { viewModel.idleSeconds },
                                    set: { viewModel.commitIdleTimeout($0) }
                                )
                            ) {
                                ForEach(viewModel.idleTimeoutOptions, id: \.self) { seconds in
                                    Text(LMSFormat.timeoutLabel(seconds)).tag(seconds)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 300)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Loaded & Sleeping Models")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(BrandTheme.ink)

                    if let status = viewModel.serviceStatus, !status.models.isEmpty {
                        StudioCard {
                            VStack(spacing: 0) {
                                ForEach(Array(status.models.enumerated()), id: \.element.id) { idx, lease in
                                    leaseRow(lease)
                                    if idx < status.models.count - 1 {
                                        Divider()
                                            .overlay(BrandTheme.hairline)
                                            .padding(.vertical, 8)
                                    }
                                }
                            }
                        }
                    } else {
                        StudioCard {
                            HStack(spacing: 10) {
                                StatusDot(color: viewModel.isServiceConnected ? BrandTheme.activeGreen : BrandTheme.sleepGray)
                                Text(
                                    viewModel.isServiceConnected
                                        ? "No models are currently loaded in memory."
                                        : "model-service is not running. Start it to view live leases and sleep models."
                                )
                                .font(.system(size: 12))
                                .foregroundStyle(BrandTheme.secondaryInk)
                                Spacer()
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private func leaseRow(_ lease: LoadedModelStatus) -> some View {
        HStack(spacing: 10) {
            StatusDot(
                color: lease.busy
                    ? BrandTheme.busyAmber
                    : (lease.sleeping ? BrandTheme.sleepGray : BrandTheme.activeGreen)
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(lease.model)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(BrandTheme.ink)
                        .lineLimit(1)
                    if let cap = lease.capability {
                        CapabilityPill(text: cap.uppercased(), highlighted: true)
                    }
                }
                Text(lease.app)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(BrandTheme.secondaryInk)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(LMSFormat.bytes(lease.bytes))
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(BrandTheme.ink)
                Text(lease.busy ? "Busy" : (lease.sleeping ? "Sleeping" : LMSFormat.idleDuration(lease.idleSeconds)))
                    .font(.system(size: 10.5, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(BrandTheme.secondaryInk)
            }
            Button("Sleep") {
                Task { await viewModel.sleep(app: lease.app) }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .disabled(lease.busy || lease.sleeping)
        }
    }
}
