import LMSStudioCore
import SwiftUI

@main
struct LMSStudioApp: App {
    @State private var viewModel = StudioViewModel()

    var body: some Scene {
        Window("LMS Studio", id: "studio") {
            StudioRootView(viewModel: viewModel)
                .frame(minWidth: 680, minHeight: 500)
                .background(BrandTheme.canvas)
                .onAppear {
                    viewModel.start()
                }
        }
        .defaultSize(width: 680, height: 500)
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarView(viewModel: viewModel)
        } label: {
            HalftoneGridMark(size: 16, monochrome: true)
        }
        .menuBarExtraStyle(.window)
    }
}

struct StudioRootView: View {
    @Bindable var viewModel: StudioViewModel

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
                .overlay(BrandTheme.hairline)

            if let banner = viewModel.errorBanner {
                bannerView(text: banner, isError: true) {
                    viewModel.errorBanner = nil
                }
            } else if let info = viewModel.infoBanner {
                bannerView(text: info, isError: false) {
                    viewModel.infoBanner = nil
                }
            }

            Group {
                switch viewModel.selectedTab {
                case .models:
                    ModelsTabView(viewModel: viewModel)
                case .memory:
                    MemoryTabView(viewModel: viewModel)
                case .apps:
                    AppsTabView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(BrandTheme.canvas)
        .sheet(item: $viewModel.catalogSheetCapability) { capability in
            CatalogPickerSheet(capability: capability, viewModel: viewModel)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 9) {
                HalftoneGridMark(size: 20)
                Text("LMS Studio")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(BrandTheme.ink)
            }

            Spacer()

            Picker("Section", selection: $viewModel.selectedTab) {
                ForEach(StudioTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)

            Spacer()

            HStack(spacing: 6) {
                StatusDot(color: viewModel.isServiceConnected ? BrandTheme.activeGreen : BrandTheme.sleepGray)
                Text(viewModel.isServiceConnected ? "Live" : "Offline")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(BrandTheme.secondaryInk)
            }
            .help(viewModel.isServiceConnected ? "Connected to model-service" : "model-service is not running")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(BrandTheme.surface)
    }

    private func bannerView(text: String, isError: Bool, dismiss: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(isError ? BrandTheme.busyAmber : BrandTheme.cobalt)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(BrandTheme.ink)
                .lineLimit(1)
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(BrandTheme.secondaryInk)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .background(isError ? BrandTheme.busyAmber.opacity(0.09) : BrandTheme.cobalt.opacity(0.07))
        .overlay(alignment: .bottom) {
            Divider().overlay(BrandTheme.hairline)
        }
    }
}
