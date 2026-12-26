import SwiftUI

struct PresetSidebarView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Motion Presets
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeader(title: "MOTION PRESETS", count: viewModel.library.builtInPresets.count, theme: theme)
                        ForEach(viewModel.library.builtInPresets) { preset in
                            PresetRow(
                                curve: preset,
                                isActive: viewModel.activePresetName == preset.name,
                                isGhost: viewModel.compareEnabled && viewModel.ghostPresetName == preset.name,
                                theme: theme,
                                onSelectA: { viewModel.selectPreset(preset, asGhost: false) },
                                onSelectB: { viewModel.selectPreset(preset, asGhost: true) }
                            )
                        }
                    }

                    // Extracted Video Clips
                    if !viewModel.library.extractedClips.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeader(title: "EXTRACTED CLIPS", count: viewModel.library.extractedClips.count, theme: theme)
                            ForEach(viewModel.library.extractedClips) { clip in
                                PresetRow(
                                    curve: clip,
                                    isActive: viewModel.activePresetName == clip.name,
                                    isGhost: viewModel.compareEnabled && viewModel.ghostPresetName == clip.name,
                                    theme: theme,
                                    onSelectA: { viewModel.selectPreset(clip, asGhost: false) },
                                    onSelectB: { viewModel.selectPreset(clip, asGhost: true) }
                                )
                            }
                        }
                    }

                    // Custom Saved Curves
                    if !viewModel.library.customCurves.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeader(title: "SAVED CURVES", count: viewModel.library.customCurves.count, theme: theme)
                            ForEach(viewModel.library.customCurves) { saved in
                                PresetRow(
                                    curve: saved,
                                    isActive: viewModel.activePresetName == saved.name,
                                    isGhost: viewModel.compareEnabled && viewModel.ghostPresetName == saved.name,
                                    theme: theme,
                                    onSelectA: { viewModel.selectPreset(saved, asGhost: false) },
                                    onSelectB: { viewModel.selectPreset(saved, asGhost: true) }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
            }

            // Drop Screen Recording well pinned cleanly to bottom
            Button {
                viewModel.showImportDialog = true
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(theme.accent)
                    Text("Drop Screen Recording")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.ink)
                    Text("Extracts SwiftUI spring & bounce on-device via CoreVideo.")
                        .font(.system(size: 10.5))
                        .foregroundColor(theme.inkSecondary)
                        .multilineTextAlignment(.center)
                    Text("⌘I")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(theme.inkTertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(theme.surface)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(theme.rule, lineWidth: 0.75))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .padding(.horizontal, 10)
                .background(theme.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                        .foregroundColor(theme.ruleStrong)
                )
            }
            .buttonStyle(.plain)
            .padding(12)
            .help("Import .mov or .mp4 screen recording (⌘I)")
        }
        .background(theme.surface)
        .overlay(alignment: .trailing) {
            Rectangle().fill(theme.rule).frame(width: 1)
        }
    }
}

private struct SectionHeader: View {
    let title: String
    let count: Int
    let theme: HorologyTheme

    var body: some View {
        HStack {
            Text(title)
                .font(HorologyTypography.sectionLabel)
                .tracking(0.8)
                .foregroundColor(theme.inkTertiary)
            Spacer()
            Text("\(count)")
                .font(HorologyTypography.sectionLabel.monospacedDigit())
                .foregroundColor(theme.inkTertiary)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 2)
    }
}

private struct PresetRow: View {
    let curve: SavedCurve
    let isActive: Bool
    let isGhost: Bool
    let theme: HorologyTheme
    let onSelectA: () -> Void
    let onSelectB: () -> Void

    var body: some View {
        Button(action: onSelectA) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(curve.name)
                            .font(HorologyTypography.presetName)
                            .foregroundColor(theme.ink)
                            .lineLimit(1)
                        if isGhost {
                            Text("B")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(theme.ghost)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(theme.ghostSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                    }
                    Text(metaText)
                        .font(HorologyTypography.presetMeta.monospacedDigit())
                        .foregroundColor(theme.inkTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                SpringSparkline(
                    params: curve.params,
                    color: isActive ? theme.accent : (isGhost ? theme.ghost : theme.inkTertiary),
                    lineWidth: isActive ? 1.8 : 1.3
                )
                .frame(width: 36, height: 18)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isActive ? theme.background : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isActive ? theme.ruleStrong : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Load as Specimen A") { onSelectA() }
            Button("Compare as Ghost B") { onSelectB() }
        }
        .accessibilityLabel("\(curve.name), \(metaText)")
    }

    private var metaText: String {
        if let r2 = curve.fitR2 {
            return String(format: "R² %.4f · %.2fs", r2, curve.params.duration)
        }
        let bSign = curve.params.bounce > 0.005 ? "+" : ""
        return String(format: "%.2fs · %@%.2f", curve.params.duration, bSign, curve.params.bounce)
    }
}
