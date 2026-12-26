import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var viewModel: BenchViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager

    @State private var isDropTargeted = false

    var body: some View {
        let theme = HorologyTheme(colorScheme: colorScheme)

        VStack(spacing: 0) {
            TopToolbarView(viewModel: viewModel, theme: theme)

            GeometryReader { geo in
                let isCompact = geo.size.width < 1140
                let leftW: CGFloat = isCompact ? 204 : 244
                let rightW: CGFloat = isCompact ? 296 : 344

                HStack(spacing: 0) {
                    if viewModel.showLeftRail {
                        PresetSidebarView(viewModel: viewModel, theme: theme)
                            .frame(width: leftW)
                    }

                    Group {
                        switch viewModel.mode {
                        case .bench:
                            benchCanvas(theme: theme)
                        case .reverseEngineer:
                            ReverseEngineerView(viewModel: viewModel, theme: theme)
                        case .library:
                            LibraryView(viewModel: viewModel, theme: theme)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if viewModel.showRightInspector && viewModel.mode == .bench {
                        InspectorPanelView(viewModel: viewModel, theme: theme)
                            .frame(width: rightW)
                    }
                }
            }
        }
        .background(theme.background)
        .overlay(alignment: .top) {
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(HorologyTypography.body)
                    .foregroundColor(theme.isDark ? Color(hex: 0x111214) : Color(hex: 0xFAF8F3))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.isDark ? theme.ink : Color(hex: 0x171614))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .shadow(color: Color.black.opacity(0.22), radius: 10, y: 4)
                    .padding(.top, 60)
                    .onTapGesture { viewModel.toastMessage = nil }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(theme.accent, style: StrokeStyle(lineWidth: 2.5, dash: [8, 5]))
                    .background(theme.accent.opacity(0.08))
                    .padding(12)
                    .overlay(
                        VStack(spacing: 8) {
                            Image(systemName: "film.stack")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(theme.accent)
                            Text("Drop video to extract spring physics")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(theme.ink)
                        }
                    )
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL, .movie, .quickTimeMovie, .mpeg4Movie], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
        .fileImporter(
            isPresented: $viewModel.showImportDialog,
            allowedContentTypes: [.movie, .quickTimeMovie, .mpeg4Movie],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    let accessed = url.startAccessingSecurityScopedResource()
                    viewModel.analyzeVideo(url: url)
                    if accessed {
                        // Keep read alive briefly while AVAssetReader loads asynchronously
                        Task {
                            try? await Task.sleep(nanoseconds: 10_000_000_000)
                            url.stopAccessingSecurityScopedResource()
                        }
                    }
                }
            case .failure(let error):
                viewModel.showToast("Could not open video: \(error.localizedDescription)")
            }
        }
        .onAppear {
            viewModel.undoManager = undoManager
            let effective = viewModel.qaOverrideReduceMotion ?? reduceMotion
            viewModel.simulation.reduceMotion = effective
            viewModel.haptics.reduceMotion = effective
        }
        .onChange(of: reduceMotion) { _, next in
            let effective = viewModel.qaOverrideReduceMotion ?? next
            viewModel.simulation.reduceMotion = effective
            viewModel.haptics.reduceMotion = effective
        }
        .preferredColorScheme(preferredScheme)
        .frame(minWidth: 960, minHeight: 620)
    }

    private func benchCanvas(theme: HorologyTheme) -> some View {
        let m = viewModel.metricsA
        return VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(viewModel.activePresetName)
                        .font(HorologyTypography.stageTitle)
                        .foregroundColor(theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 12)
                    HStack(spacing: 14) {
                        readoutItem(label: "ζ", value: String(format: "%.3f (%@)", m.dampingRatio, viewModel.paramsA.regimeDescription), color: theme.ink, theme: theme)
                            .help("Damping ratio ζ: < 1 bounces, = 1 stops fastest without overshoot, > 1 eases slowly.")
                        readoutItem(label: "ω₀", value: String(format: "%.2f rad/s", m.naturalFrequency), color: theme.ink, theme: theme)
                            .help("Undamped natural angular frequency (√(k/m)).")
                        readoutItem(label: "overshoot", value: String(format: "+%.2f%%", m.peakOvershootPercent), color: m.peakOvershootPercent > 0.25 ? theme.accent : theme.ink, theme: theme)
                            .help("Peak travel past target x = 1.00 before settling.")
                    }
                    .fixedSize()
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.activePresetName)
                        .font(HorologyTypography.stageTitle)
                        .foregroundColor(theme.ink)
                        .lineLimit(1)
                    HStack(spacing: 12) {
                        readoutItem(label: "ζ", value: String(format: "%.3f", m.dampingRatio), color: theme.ink, theme: theme)
                        readoutItem(label: "ω₀", value: String(format: "%.1f", m.naturalFrequency), color: theme.ink, theme: theme)
                        readoutItem(label: "ovsh", value: String(format: "+%.1f%%", m.peakOvershootPercent), color: m.peakOvershootPercent > 0.25 ? theme.accent : theme.ink, theme: theme)
                    }
                    .fixedSize()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 2)

            KineticTrackView(viewModel: viewModel, theme: theme)
                .frame(height: viewModel.selectedIdiom == .pendulum ? 210 : (viewModel.compareEnabled ? 196 : 148))

            ScopesView(viewModel: viewModel, theme: theme)
                .frame(minHeight: 220, maxHeight: .infinity)

            TelemetryStripView(metrics: m, theme: theme)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(theme.background)
    }

    private func readoutItem(label: String, value: String, color: Color, theme: HorologyTheme) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(HorologyTypography.presetMeta)
                .foregroundColor(theme.inkTertiary)
            Text(value)
                .font(HorologyTypography.readout.monospacedDigit())
                .foregroundColor(color)
        }
    }

    private var preferredScheme: ColorScheme? {
        switch viewModel.appearanceOverride {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else {
                return
            }
            Task { @MainActor in
                viewModel.analyzeVideo(url: url)
            }
        }
        return true
    }
}
