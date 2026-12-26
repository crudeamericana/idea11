import SwiftUI

struct TopToolbarView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        HStack(spacing: 12) {
            // Left: brand identity + sidebar toggle
            HStack(spacing: 10) {
                Button {
                    viewModel.showLeftRail.toggle()
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(theme.inkSecondary)
                        .frame(width: 28, height: 28)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Toggle Sidebar (⌃⌘S)")
                .accessibilityLabel("Toggle Preset Sidebar")

                Text("ESCAPEMENT")
                    .font(HorologyTypography.brand)
                    .tracking(0.8)
                    .foregroundColor(theme.ink)

                Divider()
                    .frame(height: 16)
                    .overlay(theme.rule)

                Text(statusBadgeText)
                    .font(HorologyTypography.sectionLabel)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(statusBadgeColor)
            }

            Spacer(minLength: 8)

            // Center: primary mode switcher
            HStack(spacing: 2) {
                ForEach(AppMode.allCases) { appMode in
                    let active = (viewModel.mode == appMode)
                    Button {
                        viewModel.mode = appMode
                    } label: {
                        Text(appMode.rawValue)
                            .font(HorologyTypography.body)
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundColor(active ? theme.ink : theme.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(active ? theme.surface : Color.clear)
                                    .shadow(color: active && !theme.isDark ? Color.black.opacity(0.08) : .clear, radius: 2, y: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(appMode == .bench ? "Live tactile spring bench & scopes (⌘1)" : (appMode == .reverseEngineer ? "Extract spring physics from any .mov/.mp4 recording (⌘2)" : "Browse, search & import/export saved curves (⌘3)"))
                }
            }
            .padding(2)
            .background(theme.surfaceSecondary)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.rule, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 7))

            Spacer(minLength: 8)

            // Right: quick controls + Copy primary CTA (adapts cleanly on compact widths!)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    rightChips(showShortcuts: true, compactCopy: false)
                }
                .fixedSize()

                HStack(spacing: 5) {
                    rightChips(showShortcuts: false, compactCopy: true)
                }
                .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(theme.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.rule).frame(height: 1)
        }
    }

    @ViewBuilder
    private func rightChips(showShortcuts: Bool, compactCopy: Bool) -> some View {
        ToolbarChip(
            title: "A/B",
            shortcut: showShortcuts ? "B" : nil,
            isOn: viewModel.compareEnabled,
            theme: theme
        ) {
            viewModel.compareEnabled.toggle()
        }
        .help("Toggle A/B comparison race (B / ⌥B)")

        ToolbarChip(
            title: "Ticks",
            shortcut: showShortcuts ? "M" : nil,
            isOn: viewModel.audioEnabled,
            theme: theme
        ) {
            viewModel.audioEnabled.toggle()
        }
        .help("Toggle escapement audio ticks (M / ⌥M)")

        ToolbarChip(
            title: viewModel.simulation.speedLabel,
            shortcut: showShortcuts ? "S" : nil,
            isOn: viewModel.simulation.playbackSpeed < 0.99,
            theme: theme
        ) {
            viewModel.simulation.cyclePlaybackSpeed()
        }
        .help("Cycle playback speed: 1× / 0.25× / 0.1× (S / ⌥S)")

        Button {
            viewModel.copyCode()
        } label: {
            HStack(spacing: 5) {
                Text(compactCopy ? "Copy" : "Copy \(viewModel.exportFormat.rawValue)")
                    .font(HorologyTypography.body.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                if showShortcuts {
                    Text("⇧⌘C")
                        .font(.system(size: 10, design: .monospaced))
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(theme.isDark ? Color.black.opacity(0.20) : Color.white.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            }
            .foregroundColor(theme.isDark ? Color(hex: 0x111214) : Color(hex: 0xFAF8F3))
            .padding(.horizontal, compactCopy ? 10 : 11)
            .padding(.vertical, 6)
            .background(theme.isDark ? theme.accent : theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help("Copy active code export (⇧⌘C)")

        if viewModel.mode == .bench {
            Button {
                viewModel.showRightInspector.toggle()
            } label: {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(viewModel.showRightInspector ? theme.ink : theme.inkSecondary)
                    .frame(width: 28, height: 28)
                    .background(theme.background)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Toggle Inspector (⌥⌘I)")
            .accessibilityLabel("Toggle Inspector")
        }
    }

    private var statusBadgeText: String {
        if viewModel.simulation.reduceMotion { return "REDUCE MOTION" }
        if viewModel.simulation.isAnimating { return "LIVE · 120 Hz" }
        return "READY"
    }

    private var statusBadgeColor: Color {
        if viewModel.simulation.reduceMotion { return theme.brass }
        if viewModel.simulation.isAnimating { return theme.accent }
        return theme.inkTertiary
    }
}

private struct ToolbarChip: View {
    let title: String
    let shortcut: String?
    let isOn: Bool
    let theme: HorologyTheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(HorologyTypography.control)
                    .lineLimit(1)
                    .fixedSize()
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 9.5, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(theme.surface)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(isOn ? theme.accent.opacity(0.45) : theme.rule, lineWidth: 0.75))
                        .foregroundColor(isOn ? theme.accent : theme.inkTertiary)
                }
            }
            .foregroundColor(isOn ? theme.accent : theme.inkSecondary)
            .padding(.horizontal, shortcut == nil ? 8 : 9)
            .padding(.vertical, 5)
            .background(isOn ? theme.accentSoft : theme.background)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isOn ? theme.accent : theme.rule, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
