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

                Text(viewModel.simulation.isAnimating ? "LIVE · 120 Hz" : "READY")
                    .font(HorologyTypography.sectionLabel)
                    .foregroundColor(viewModel.simulation.isAnimating ? theme.accent : theme.inkTertiary)
            }

            Spacer(minLength: 12)

            // Center: primary mode switcher
            HStack(spacing: 2) {
                ForEach(AppMode.allCases) { appMode in
                    let active = (viewModel.mode == appMode)
                    Button {
                        viewModel.mode = appMode
                    } label: {
                        Text(appMode.rawValue)
                            .font(HorologyTypography.body)
                            .foregroundColor(active ? theme.ink : theme.inkSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(active ? theme.surface : Color.clear)
                                    .shadow(color: active && !theme.isDark ? Color.black.opacity(0.08) : .clear, radius: 2, y: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(theme.surfaceSecondary)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.rule, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 7))

            Spacer(minLength: 12)

            // Right: quick controls + Copy primary CTA
            HStack(spacing: 8) {
                ToolbarChip(
                    title: "A/B Race",
                    shortcut: "B",
                    isOn: viewModel.compareEnabled,
                    theme: theme
                ) {
                    viewModel.compareEnabled.toggle()
                }

                ToolbarChip(
                    title: "Ticks",
                    shortcut: "M",
                    isOn: viewModel.audioEnabled,
                    theme: theme
                ) {
                    viewModel.audioEnabled.toggle()
                }

                ToolbarChip(
                    title: viewModel.simulation.speedLabel,
                    shortcut: "S",
                    isOn: viewModel.simulation.playbackSpeed < 0.99,
                    theme: theme
                ) {
                    viewModel.simulation.cyclePlaybackSpeed()
                }

                Button {
                    viewModel.copyCode()
                } label: {
                    HStack(spacing: 6) {
                        Text("Copy \(viewModel.exportFormat.rawValue)")
                            .font(HorologyTypography.body.weight(.semibold))
                        Text("⇧⌘C")
                            .font(.system(size: 10, design: .monospaced))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(theme.isDark ? Color.black.opacity(0.20) : Color.white.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .foregroundColor(theme.isDark ? Color(hex: 0x111214) : Color(hex: 0xFAF8F3))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(theme.isDark ? theme.accent : theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Copy active code export (⇧⌘C)")

                Button {
                    viewModel.showRightInspector.toggle()
                } label: {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(theme.inkSecondary)
                        .frame(width: 28, height: 28)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Toggle Inspector (⌥⌘I)")
                .accessibilityLabel("Toggle Inspector")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(theme.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.rule).frame(height: 1)
        }
    }
}

private struct ToolbarChip: View {
    let title: String
    let shortcut: String
    let isOn: Bool
    let theme: HorologyTheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(HorologyTypography.control)
                Text(shortcut)
                    .font(.system(size: 9.5, design: .monospaced))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(isOn ? theme.accent.opacity(0.45) : theme.rule, lineWidth: 0.75))
                    .foregroundColor(isOn ? theme.accent : theme.inkTertiary)
            }
            .foregroundColor(isOn ? theme.accent : theme.inkSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isOn ? theme.accentSoft : theme.background)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isOn ? theme.accent : theme.rule, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}
