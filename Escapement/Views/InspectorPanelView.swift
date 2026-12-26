import SwiftUI

struct InspectorPanelView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        let m = viewModel.metricsA
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Parameter Barrel Header + Mode toggle
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text("SPRING BARREL")
                                .font(HorologyTypography.sectionLabel)
                                .tracking(0.8)
                                .foregroundColor(theme.inkTertiary)
                            Spacer()
                            Button {
                                viewModel.resetParameters()
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(theme.inkTertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Reset spring to Detent Snap (⌥⌘R)")
                            .accessibilityLabel("Reset spring parameters")

                            Button("Save ⌘S") {
                                viewModel.saveCurrentToLibrary()
                            }
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.accent)
                            .buttonStyle(.plain)
                            .help("Save current curve to your local Library (⌘S)")
                        }

                        // Perceptual vs Physical switcher
                        HStack(spacing: 2) {
                            ForEach(ParameterInputMode.allCases) { pMode in
                                let active = viewModel.parameterInputMode == pMode
                                Button {
                                    viewModel.parameterInputMode = pMode
                                } label: {
                                    Text(pMode.rawValue)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(active ? theme.ink : theme.inkSecondary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 4)
                                        .background(RoundedRectangle(cornerRadius: 4).fill(active ? theme.surface : Color.clear))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(2)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .help("Switch between Apple perceptual Duration/Bounce and SI Stiffness/Damping/Mass sliders")

                        if viewModel.parameterInputMode == .perceptual {
                            perceptualSliders
                        } else {
                            physicalSliders
                        }
                    }

                    // Derived SI Physics Box
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("DERIVED PHYSICS")
                                .font(HorologyTypography.sectionLabel)
                                .tracking(0.8)
                                .foregroundColor(theme.inkTertiary)
                            Spacer()
                            Text("SI UNITS")
                                .font(HorologyTypography.sectionLabel)
                                .foregroundColor(theme.inkTertiary)
                        }

                        Grid(horizontalSpacing: 12, verticalSpacing: 8) {
                            GridRow {
                                SIRow(label: "k (N/m)", value: String(format: "%.1f", m.stiffness), theme: theme)
                                SIRow(label: "c (N·s/m)", value: String(format: "%.1f", m.damping), theme: theme)
                            }
                            GridRow {
                                SIRow(label: "ratio ζ", value: String(format: "%.3f", m.dampingRatio), theme: theme)
                                SIRow(label: "ω₀ rad/s", value: String(format: "%.2f", m.naturalFrequency), theme: theme)
                            }
                        }
                        .padding(11)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.rule, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .help("Exact SI values: ζ < 1 bounces (underdamped), ζ = 1 stops fastest with no overshoot, ζ > 1 eases slowly.")
                    }

                    // Specimen Idiom Picker
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SPECIMEN IDIOM")
                            .font(HorologyTypography.sectionLabel)
                            .tracking(0.8)
                            .foregroundColor(theme.inkTertiary)
                        HStack(spacing: 4) {
                            ForEach(SpecimenIdiom.allCases) { idiom in
                                let active = viewModel.selectedIdiom == idiom
                                Button {
                                    viewModel.selectedIdiom = idiom
                                } label: {
                                    Text(idiom.rawValue)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(active ? theme.accent : theme.inkSecondary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(active ? theme.accentSoft : theme.background)
                                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(active ? theme.accent : theme.rule, lineWidth: 1))
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                }
                                .buttonStyle(.plain)
                                .help("Preview spring as a \(idiom.rawValue) (I / ⌥I cycles idioms)")
                            }
                        }
                    }

                    // Tactile & Acoustic
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("TACTILE & ACOUSTIC")
                                .font(HorologyTypography.sectionLabel)
                                .tracking(0.8)
                                .foregroundColor(theme.inkTertiary)
                            Spacer()
                            Text("FORCE TOUCH")
                                .font(HorologyTypography.sectionLabel)
                                .foregroundColor(theme.inkTertiary)
                        }
                        HStack(spacing: 8) {
                            ToggleChip(title: "Crossing Detent", isOn: $viewModel.hapticsEnabled, theme: theme)
                                .help("Tap your Force Touch trackpad when the spring crosses target (H / ⌥H)")
                            ToggleChip(title: "Escapement Tick", isOn: $viewModel.audioEnabled, theme: theme)
                                .help("Synthesize a soft mechanical tick on crossings and settle (M / ⌥M)")
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }

            // Pinned Obsidian Code Panel
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(ExportFormat.allCases) { fmt in
                        let active = viewModel.exportFormat == fmt
                        Button {
                            viewModel.exportFormat = fmt
                        } label: {
                            Text(fmt.rawValue)
                                .font(.system(size: 10, weight: active ? .semibold : .regular, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize()
                                .foregroundColor(active ? Color(hex: 0xFAF8F3) : Color(hex: 0x9B9488))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 8)
                                .overlay(alignment: .bottom) {
                                    if active {
                                        Rectangle().fill(theme.accent).frame(height: 2)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 4)
                    Button {
                        viewModel.copyCode()
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: 0xD2CCC2))
                            .padding(.trailing, 8)
                    }
                    .buttonStyle(.plain)
                    .help("Copy snippet (⇧⌘C)")
                    .accessibilityLabel("Copy code snippet")
                }
                .padding(.horizontal, 6)
                .background(theme.codeHeader)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(theme.codeBorder).frame(height: 1)
                }

                ScrollView([.vertical, .horizontal]) {
                    Text(CodeHighlighter.highlight(viewModel.activeCodeSnippet, format: viewModel.exportFormat, theme: theme))
                        .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                        .lineSpacing(3.0)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)
                        .padding(.bottom, 12)
                }
                .frame(height: 178)
                .background(theme.codeSurface)
            }
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.codeBorder, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            .padding(.top, 6)
        }
        .background(theme.surface)
        .overlay(alignment: .leading) {
            Rectangle().fill(theme.rule).frame(width: 1)
        }
    }

    @ViewBuilder
    private var perceptualSliders: some View {
        let p = viewModel.paramsA
        VernierSlider(
            title: "Perceptual Duration",
            value: Binding(
                get: { p.duration },
                set: { v in
                    var next = viewModel.paramsA
                    next.duration = v
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.durationRange,
            unit: "s",
            precision: 2,
            defaultValue: 0.42,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Bounce",
            value: Binding(
                get: { p.bounce },
                set: { v in
                    var next = viewModel.paramsA
                    next.bounce = v
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.bounceRange,
            unit: "",
            precision: 2,
            defaultValue: 0.28,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Initial Velocity",
            value: Binding(
                get: { p.initialVelocity },
                set: { v in
                    var next = viewModel.paramsA
                    next.initialVelocity = v
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.velocityRange,
            unit: "u/s",
            precision: 2,
            defaultValue: 0.0,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Mass",
            value: Binding(
                get: { p.mass },
                set: { v in
                    var next = viewModel.paramsA
                    next.mass = v
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.massRange,
            unit: "kg",
            precision: 2,
            defaultValue: 1.0,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )
    }

    @ViewBuilder
    private var physicalSliders: some View {
        let p = viewModel.paramsA
        VernierSlider(
            title: "Stiffness (k)",
            value: Binding(
                get: { p.stiffness },
                set: { newK in
                    let next = SpringParameters.fromPhysical(
                        mass: viewModel.paramsA.mass,
                        stiffness: newK,
                        damping: viewModel.paramsA.damping,
                        initialVelocity: viewModel.paramsA.initialVelocity
                    )
                    viewModel.updateParamsA(next)
                }
            ),
            range: 20...1200,
            unit: "N/m",
            precision: 0,
            defaultValue: 224,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Damping (c)",
            value: Binding(
                get: { p.damping },
                set: { newC in
                    let next = SpringParameters.fromPhysical(
                        mass: viewModel.paramsA.mass,
                        stiffness: viewModel.paramsA.stiffness,
                        damping: newC,
                        initialVelocity: viewModel.paramsA.initialVelocity
                    )
                    viewModel.updateParamsA(next)
                }
            ),
            range: 2...80,
            unit: "N·s/m",
            precision: 1,
            defaultValue: 21.5,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Mass (m)",
            value: Binding(
                get: { p.mass },
                set: { newM in
                    let next = SpringParameters.fromPhysical(
                        mass: newM,
                        stiffness: viewModel.paramsA.stiffness,
                        damping: viewModel.paramsA.damping,
                        initialVelocity: viewModel.paramsA.initialVelocity
                    )
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.massRange,
            unit: "kg",
            precision: 2,
            defaultValue: 1.0,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )

        VernierSlider(
            title: "Initial Velocity",
            value: Binding(
                get: { p.initialVelocity },
                set: { v in
                    var next = viewModel.paramsA
                    next.initialVelocity = v
                    viewModel.updateParamsA(next)
                }
            ),
            range: SpringParameters.velocityRange,
            unit: "u/s",
            precision: 2,
            defaultValue: 0.0,
            accentColor: theme.accent,
            theme: theme,
            onTick: { viewModel.haptics.triggerDetent() }
        )
    }
}

private struct SIRow: View {
    let label: String
    let value: String
    let theme: HorologyTheme

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(theme.inkTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundColor(theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

private struct ToggleChip: View {
    let title: String
    @Binding var isOn: Bool
    let theme: HorologyTheme

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(isOn ? theme.accent : theme.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(isOn ? theme.accentSoft : theme.background)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(isOn ? theme.accent : theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}
