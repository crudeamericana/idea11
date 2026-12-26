import SwiftUI
import AppKit

struct ReverseEngineerView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header + axis picker
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Reverse-Engineer Motion")
                        .font(HorologyTypography.stageTitle)
                        .foregroundColor(theme.ink)
                    Text("Drop any .mov or .mp4 screen recording to recover its exact SwiftUI spring on-device via CoreVideo.")
                        .font(HorologyTypography.body)
                        .foregroundColor(theme.inkSecondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    Text("AXIS")
                        .font(HorologyTypography.sectionLabel)
                        .foregroundColor(theme.inkTertiary)
                    HStack(spacing: 2) {
                        ForEach(TrackingAxis.allCases) { axis in
                            let active = viewModel.trackingAxis == axis
                            Button {
                                viewModel.trackingAxis = axis
                            } label: {
                                Text(axis.rawValue)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(active ? theme.ink : theme.inkSecondary)
                                    .padding(.horizontal, 9)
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
                }
            }

            switch viewModel.videoState {
            case .idle:
                emptyAndSamplesView
            case .analyzing(let clipName):
                analyzingView(clipName: clipName)
            case .fitted(let result):
                fittedView(result: result)
            case .failed(let message):
                errorView(message: message)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.background)
    }

    private var emptyAndSamplesView: some View {
        VStack(spacing: 18) {
            Button {
                viewModel.showImportDialog = true
            } label: {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(theme.accentSoft)
                            .frame(width: 52, height: 52)
                        Image(systemName: "viewfinder.circle")
                            .font(.system(size: 26, weight: .medium))
                            .foregroundColor(theme.accent)
                    }
                    Text("Drop a Screen Recording Here")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(theme.ink)
                    Text("Accepts .mov, .mp4, or .m4v clips · 100% on-device · Nothing leaves your Mac")
                        .font(HorologyTypography.body)
                        .foregroundColor(theme.inkSecondary)
                    HStack(spacing: 6) {
                        Text("Choose Video File…")
                            .font(HorologyTypography.body.weight(.semibold))
                        Text("⌘I")
                            .font(.system(size: 10, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .foregroundColor(theme.isDark ? Color(hex: 0x111214) : Color(hex: 0xFAF8F3))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(theme.isDark ? theme.accent : theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 48)
                .background(theme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.4, dash: [6, 4]))
                        .foregroundColor(theme.ruleStrong)
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                Text("OR ANALYZE A REAL SYNTHETIC 60 FPS H.264 SAMPLE CLIP")
                    .font(HorologyTypography.sectionLabel)
                    .tracking(0.8)
                    .foregroundColor(theme.inkTertiary)

                HStack(spacing: 12) {
                    ForEach(SampleClipKind.allCases) { kind in
                        Button {
                            viewModel.analyzeSampleClip(kind)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(kind.rawValue)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(theme.ink)
                                    Spacer()
                                    SpringSparkline(params: kind.truth, color: theme.accent, lineWidth: 1.8)
                                        .frame(width: 44, height: 22)
                                }
                                Text(kind.subtitle)
                                    .font(HorologyTypography.presetMeta)
                                    .foregroundColor(theme.inkSecondary)
                                Text("Run AVFoundation Tracker →")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(theme.accent)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.surface)
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.rule, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 10)

            // Concise how-it-works / local privacy strip
            HStack(spacing: 18) {
                workflowHint(num: "01", title: "Record UI motion", detail: "QuickTime or ⌘⇧5 crop around one moving element.")
                Divider().frame(height: 28).overlay(theme.rule)
                workflowHint(num: "02", title: "Centroid tracking", detail: "AVAssetReader diffs frames against resting frame #0.")
                Divider().frame(height: 28).overlay(theme.rule)
                workflowHint(num: "03", title: "Analytical spring fit", detail: "3D Nelder-Mead recovers duration, bounce & t₀ locally.")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(theme.surface.opacity(0.75))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.rule, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 9))
        }
    }

    private func workflowHint(num: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text(num)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(theme.accent)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(theme.ink)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundColor(theme.inkSecondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func analyzingView(clipName: String) -> some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.regular)
            Text("Tracking motion centroids in \(clipName)…")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.ink)
            Text("Decoding 32BGRA frames via AVAssetReader and fitting analytical spring via Nelder-Mead.")
                .font(HorologyTypography.body)
                .foregroundColor(theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 26))
                .foregroundColor(theme.danger)
            Text("Could Not Extract Spring")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(theme.ink)
            Text(message)
                .font(HorologyTypography.body)
                .foregroundColor(theme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
            HStack(spacing: 10) {
                Button("Try Another Video") {
                    viewModel.showImportDialog = true
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .accessibilityLabel("Choose another video file")
                Button("Back to Samples") {
                    viewModel.videoState = .idle
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(36)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func fittedView(result: VideoFitResult) -> some View {
        let m = SpringSolver.analyze(params: result.fittedParams)
        return VStack(spacing: 14) {
            // Top summary bar
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.clipName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.ink)
                    Text(String(format: "%d frames · %.0f fps · %@ · %.0f ms", result.frameCount, result.fps, result.axisUsed, result.processingMillis))
                        .font(HorologyTypography.presetMeta.monospacedDigit())
                        .foregroundColor(theme.inkSecondary)
                }
                Spacer()
                BadgePill(label: "R² FIT", value: String(format: "%.4f", result.r2), color: theme.success, theme: theme)
                BadgePill(label: "RMSE", value: String(format: "%.4f", result.rmse), color: theme.ink, theme: theme)
                BadgePill(label: "DURATION", value: String(format: "%.2fs", result.fittedParams.duration), color: theme.accent, theme: theme)
                BadgePill(label: "BOUNCE", value: String(format: "%+.2f", result.fittedParams.bounce), color: theme.accent, theme: theme)
            }
            .padding(14)
            .background(theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.rule, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 9))

            // Preview frame + Fitted overlay graph
            HStack(spacing: 14) {
                // Peak motion preview with high-contrast crosshair
                VStack(spacing: 0) {
                    HStack {
                        Text("PEAK MOTION FRAME (#\(result.peakFrameIndex))")
                            .font(HorologyTypography.sectionLabel)
                            .foregroundColor(theme.inkSecondary)
                        Spacer()
                        Text("TRACKED CENTROID")
                            .font(HorologyTypography.sectionLabel)
                            .foregroundColor(theme.brass)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .overlay(alignment: .bottom) { Rectangle().fill(theme.rule).frame(height: 1) }

                    GeometryReader { geo in
                        ZStack {
                            Color(hex: 0x111214)
                            if let data = result.previewFramePNG, let nsImg = NSImage(data: data) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: geo.size.width, height: geo.size.height)
                            }
                            if let ch = result.trackedCrosshairNormalized {
                                let cx = ch.x * geo.size.width
                                let cy = ch.y * geo.size.height
                                Path { p in
                                    p.move(to: CGPoint(x: cx - 20, y: cy))
                                    p.addLine(to: CGPoint(x: cx + 20, y: cy))
                                    p.move(to: CGPoint(x: cx, y: cy - 20))
                                    p.addLine(to: CGPoint(x: cx, y: cy + 20))
                                }
                                .stroke(Color.black.opacity(0.55), lineWidth: 3.4)
                                Path { p in
                                    p.move(to: CGPoint(x: cx - 20, y: cy))
                                    p.addLine(to: CGPoint(x: cx + 20, y: cy))
                                    p.move(to: CGPoint(x: cx, y: cy - 20))
                                    p.addLine(to: CGPoint(x: cx, y: cy + 20))
                                }
                                .stroke(Color.white, lineWidth: 1.5)
                                Circle()
                                    .stroke(Color.black.opacity(0.55), lineWidth: 4.0)
                                    .frame(width: 24, height: 24)
                                    .position(x: cx, y: cy)
                                Circle()
                                    .stroke(Color.white, lineWidth: 1.8)
                                    .frame(width: 24, height: 24)
                                    .position(x: cx, y: cy)
                            }
                        }
                        .overlay(Rectangle().stroke(Color.white.opacity(0.06), lineWidth: 1))
                    }
                }
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)

                // Tracked dots vs Fitted curve with labeled axes & legend
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Text("RAW DOTS VS FITTED SPRING")
                            .font(HorologyTypography.sectionLabel)
                            .foregroundColor(theme.inkSecondary)
                            .lineLimit(1)
                        Spacer()
                        HStack(spacing: 8) {
                            HStack(spacing: 4) {
                                Circle().fill(theme.brass).frame(width: 6, height: 6)
                                Text("tracked")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(theme.inkSecondary)
                            }
                            HStack(spacing: 4) {
                                Rectangle().fill(theme.accent).frame(width: 10, height: 2)
                                Text("fitted")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(theme.inkSecondary)
                            }
                        }
                        Text("t₀ = \(String(format: "%.2fs", result.startTime))")
                            .font(HorologyTypography.sectionLabel.monospacedDigit())
                            .foregroundColor(theme.accent)
                            .fixedSize()
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .overlay(alignment: .bottom) { Rectangle().fill(theme.rule).frame(height: 1) }

                    GeometryReader { geo in
                        let padL: CGFloat = 34
                        let padR: CGFloat = 16
                        let padT: CGFloat = 18
                        let padB: CGFloat = 24
                        let pw = max(10, geo.size.width - padL - padR)
                        let ph = max(10, geo.size.height - padT - padB)
                        let maxT = max(0.5, result.durationSeconds)
                        let xPx: (Double) -> CGFloat = { t in padL + CGFloat(t / maxT) * pw }
                        let yPx: (Double) -> CGFloat = { v in padT + (1.0 - CGFloat((v + 0.12) / 1.44)) * ph }

                        ZStack(alignment: .topLeading) {
                            Canvas { ctx, _ in
                                for g in [0.0, 0.5, 1.0] {
                                    var p = Path()
                                    p.move(to: CGPoint(x: padL, y: yPx(g)))
                                    p.addLine(to: CGPoint(x: padL + pw, y: yPx(g)))
                                    ctx.stroke(p, with: .color(g == 1.0 ? theme.ruleStrong : theme.gridLine), style: StrokeStyle(lineWidth: 1, dash: g == 1.0 ? [4, 4] : []))
                                }

                                for frac in [0.0, 0.5, 1.0] {
                                    var vp = Path()
                                    let tx = xPx(maxT * frac)
                                    vp.move(to: CGPoint(x: tx, y: padT))
                                    vp.addLine(to: CGPoint(x: tx, y: padT + ph))
                                    ctx.stroke(vp, with: .color(theme.gridLine), lineWidth: 1)
                                }

                                var fitPath = Path()
                                for i in 0...180 {
                                    let t = maxT * Double(i) / 180.0
                                    let y = SpringSolver.state(at: t - result.startTime, from: 0, velocity: 0, target: 1.0, params: result.fittedParams).position
                                    let pt = CGPoint(x: xPx(t), y: yPx(y))
                                    if i == 0 { fitPath.move(to: pt) } else { fitPath.addLine(to: pt) }
                                }
                                ctx.stroke(fitPath, with: .color(theme.accent), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))

                                for s in result.rawSamples {
                                    let pt = CGPoint(x: xPx(s.time), y: yPx(s.normalizedValue))
                                    let r = CGRect(x: pt.x - 2.6, y: pt.y - 2.6, width: 5.2, height: 5.2)
                                    ctx.fill(Path(ellipseIn: r), with: .color(theme.brass))
                                }
                            }

                            Text("1.0")
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.inkTertiary)
                                .position(x: 17, y: yPx(1.0))
                            Text("0.0")
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.inkTertiary)
                                .position(x: 17, y: yPx(0.0))

                            Text("0ms")
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.inkTertiary)
                                .position(x: xPx(0), y: geo.size.height - 11)
                            Text("\(Int(round(maxT * 500)))ms")
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.inkTertiary)
                                .position(x: xPx(maxT * 0.5), y: geo.size.height - 11)
                            Text(String(format: "%.2fs", maxT))
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.inkTertiary)
                                .position(x: min(geo.size.width - 20, xPx(maxT)), y: geo.size.height - 11)
                        }
                    }
                    .background(theme.scopeWell)
                }
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: 330)

            // Action strip
            HStack(spacing: 10) {
                Button("Load into Bench (A)") {
                    viewModel.loadFittedResultIntoBench(result, asGhost: false)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)

                Button("Compare as Ghost (B)") {
                    viewModel.loadFittedResultIntoBench(result, asGhost: true)
                }
                .buttonStyle(.bordered)

                Button("Save to Extracted Clips") {
                    viewModel.saveFittedResultToLibrary(result)
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Analyze Another Clip") {
                    viewModel.videoState = .idle
                }
                .buttonStyle(.plain)
                .font(HorologyTypography.body)
                .foregroundColor(theme.inkSecondary)
            }

            // Inline recovered code preview + derived SI physics strip
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("RECOVERED \(viewModel.exportFormat.rawValue.uppercased())")
                            .font(HorologyTypography.sectionLabel)
                            .foregroundColor(Color(hex: 0xB8B1A6))
                        Spacer()
                        Button {
                            let code = CodeExporter.export(format: viewModel.exportFormat, name: result.clipName, params: result.fittedParams)
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(code, forType: .string)
                            viewModel.showToast("Copied extracted \(viewModel.exportFormat.rawValue) snippet")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 10))
                                Text("Copy")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            }
                            .foregroundColor(Color(hex: 0xFAF8F3))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(theme.codeHeader)
                    .overlay(alignment: .bottom) { Rectangle().fill(theme.codeBorder).frame(height: 1) }

                    ScrollView {
                        let snippet = CodeExporter.export(format: viewModel.exportFormat, name: result.clipName, params: result.fittedParams)
                        Text(CodeHighlighter.highlight(snippet, format: viewModel.exportFormat, theme: theme))
                            .font(.system(size: 11, design: .monospaced))
                            .lineSpacing(3.2)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    }
                    .background(theme.codeSurface)
                }
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.codeBorder, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .frame(maxWidth: .infinity, minHeight: 145)

                VStack(alignment: .leading, spacing: 10) {
                    Text("RECOVERED SI PARAMETERS")
                        .font(HorologyTypography.sectionLabel)
                        .foregroundColor(theme.inkTertiary)
                    Grid(horizontalSpacing: 16, verticalSpacing: 8) {
                        GridRow {
                            miniSI("stiffness k", String(format: "%.1f N/m", m.stiffness))
                            miniSI("damping c", String(format: "%.1f N·s/m", m.damping))
                        }
                        GridRow {
                            miniSI("ratio ζ", String(format: "%.3f", m.dampingRatio))
                            miniSI("natural ω₀", String(format: "%.2f rad/s", m.naturalFrequency))
                        }
                        GridRow {
                            miniSI("settling (1%)", "\(Int(round(m.settlingTime * 1000))) ms")
                            miniSI("overshoot", String(format: "+%.2f%%", m.peakOvershootPercent))
                        }
                    }
                    Spacer()
                }
                .padding(14)
                .frame(width: 280)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.rule, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func miniSI(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(theme.inkTertiary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundColor(theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BadgePill: View {
    let label: String
    let value: String
    let color: Color
    let theme: HorologyTheme

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundColor(theme.inkTertiary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundColor(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
