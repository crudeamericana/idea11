import SwiftUI

struct LibraryView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    @State private var renamingCurve: SavedCurve?
    @State private var renameDraft: String = ""

    private let columns = [
        GridItem(.adaptive(minimum: 230, maximum: 320), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Motion Library")
                        .font(HorologyTypography.stageTitle)
                        .foregroundColor(theme.ink)
                    Text("\(viewModel.library.builtInPresets.count) calibrated presets · \(viewModel.library.customCurves.count) saved · \(viewModel.library.extractedClips.count) extracted")
                        .font(HorologyTypography.presetMeta)
                        .foregroundColor(theme.inkSecondary)
                }
                Spacer()

                HStack(spacing: 2) {
                    ForEach(LibraryFilter.allCases) { f in
                        let active = viewModel.libraryFilter == f
                        Button {
                            viewModel.libraryFilter = f
                        } label: {
                            Text(f.rawValue)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(active ? theme.ink : theme.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 4).fill(active ? theme.surface : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(theme.surfaceSecondary)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(theme.inkTertiary)
                    TextField("Search curves…", text: $viewModel.librarySearchQuery)
                        .textFieldStyle(.plain)
                        .font(HorologyTypography.body)
                    if !viewModel.librarySearchQuery.isEmpty {
                        Button {
                            viewModel.librarySearchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(theme.inkTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search query")
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .frame(width: 205)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                Button("Export") { viewModel.exportLibraryPack() }
                    .buttonStyle(.bordered)
                Button("Import") { viewModel.importLibraryPack() }
                    .buttonStyle(.bordered)
            }

            let items = viewModel.filteredLibraryItems
            if items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: viewModel.librarySearchQuery.isEmpty ? "waveform.path.badge.plus" : "magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundColor(theme.inkTertiary)
                    Text(emptyTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(theme.ink)
                    Text(emptySubtitle)
                        .font(HorologyTypography.body)
                        .foregroundColor(theme.inkSecondary)
                        .multilineTextAlignment(.center)
                    if !viewModel.librarySearchQuery.isEmpty {
                        Button("Clear Search") {
                            viewModel.librarySearchQuery = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.accent)
                        .padding(.top, 4)
                    } else {
                        Button("Save Current Bench Curve") {
                            viewModel.saveCurrentToLibrary()
                            viewModel.libraryFilter = .all
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.accent)
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(items) { item in
                            LibraryCard(
                                curve: item,
                                isActive: viewModel.activePresetName == item.name,
                                theme: theme,
                                onLoadA: {
                                    viewModel.selectPreset(item, asGhost: false)
                                    viewModel.mode = .bench
                                },
                                onLoadB: {
                                    viewModel.selectPreset(item, asGhost: true)
                                    viewModel.mode = .bench
                                },
                                onDuplicate: {
                                    viewModel.duplicateCurve(id: item.id)
                                },
                                onRename: {
                                    renamingCurve = item
                                    renameDraft = item.name
                                },
                                onDelete: {
                                    viewModel.deleteCurve(id: item.id)
                                }
                            )
                        }
                    }
                    .padding(.bottom, 16)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.background)
        .alert("Rename Curve", isPresented: Binding(get: { renamingCurve != nil }, set: { if !$0 { renamingCurve = nil } })) {
            TextField("Curve Name", text: $renameDraft)
            Button("Cancel", role: .cancel) { renamingCurve = nil }
            Button("Save") {
                if let c = renamingCurve {
                    viewModel.renameCurve(id: c.id, to: renameDraft)
                }
                renamingCurve = nil
            }
        }
    }

    private var emptyTitle: String {
        if !viewModel.librarySearchQuery.isEmpty { return "No Matching Curves" }
        switch viewModel.libraryFilter {
        case .custom: return "No Saved Curves Yet"
        case .extracted: return "No Extracted Clips Yet"
        default: return "Library Is Empty"
        }
    }

    private var emptySubtitle: String {
        if !viewModel.librarySearchQuery.isEmpty {
            return "No preset or saved curve matched “\(viewModel.librarySearchQuery)”."
        }
        switch viewModel.libraryFilter {
        case .custom: return "Tune a spring on the Bench and press ⌘S to save it locally."
        case .extracted: return "Drop a .mov or .mp4 screen recording in Reverse-Engineer to extract and store real app curves."
        default: return "Save a curve from the Bench or import a JSON curve pack."
        }
    }
}

private struct LibraryCard: View {
    let curve: SavedCurve
    let isActive: Bool
    let theme: HorologyTheme
    let onLoadA: () -> Void
    let onLoadB: () -> Void
    let onDuplicate: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let m = SpringSolver.analyze(params: curve.params)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(curve.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(theme.ink)
                        .lineLimit(1)
                    Text(sourceTag)
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(curve.sourceType == .extractedVideo ? theme.brass : theme.inkTertiary)
                }
                Spacer()
                if curve.sourceType != .builtIn {
                    Menu {
                        Button("Load as A", action: onLoadA)
                        Button("Compare as B", action: onLoadB)
                        Divider()
                        Button("Rename…", action: onRename)
                        Button("Duplicate", action: onDuplicate)
                        Divider()
                        Button("Delete", role: .destructive, action: onDelete)
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(theme.inkSecondary)
                            .frame(width: 24, height: 20)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
            }

            SpringSparkline(
                params: curve.params,
                color: isActive ? theme.accent : (curve.sourceType == .extractedVideo ? theme.brass : theme.ink),
                lineWidth: 2.0
            )
            .frame(height: 44)
            .padding(.horizontal, 6)
            .background(theme.scopeWell)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 6))

            HStack {
                Text(String(format: "%.2fs · %+.2f bnc", curve.params.duration, curve.params.bounce))
                    .font(HorologyTypography.presetMeta.monospacedDigit())
                    .foregroundColor(theme.inkSecondary)
                Spacer()
                Text("\(Int(round(m.settlingTime * 1000)))ms")
                    .font(HorologyTypography.presetMeta.monospacedDigit())
                    .foregroundColor(theme.inkTertiary)
            }

            HStack(spacing: 8) {
                Button("Load A", action: onLoadA)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button("Compare B", action: onLoadB)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Spacer()
            }
        }
        .padding(13)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(isActive ? theme.accent : theme.rule, lineWidth: isActive ? 1.4 : 1))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var sourceTag: String {
        switch curve.sourceType {
        case .builtIn: return "PRESET"
        case .custom: return "SAVED"
        case .extractedVideo:
            if let r2 = curve.fitR2 {
                return String(format: "VIDEO · R² %.4f", r2)
            }
            return "EXTRACTED"
        }
    }
}
