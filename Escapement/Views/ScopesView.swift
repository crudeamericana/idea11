import SwiftUI

struct ScopesView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        GeometryReader { geo in
            if geo.size.width < 560 {
                VStack(spacing: 10) {
                    DisplacementScopeCard(viewModel: viewModel, theme: theme)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    PhasePortraitCard(viewModel: viewModel, theme: theme)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                HStack(spacing: 14) {
                    DisplacementScopeCard(viewModel: viewModel, theme: theme)
                        .frame(maxWidth: .infinity)
                    PhasePortraitCard(viewModel: viewModel, theme: theme)
                        .frame(minWidth: 230, idealWidth: 310, maxWidth: 380)
                }
            }
        }
    }
}

private struct DisplacementScopeCard: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        let paramsA = viewModel.paramsA
        let paramsB = viewModel.paramsB
        let metrics = viewModel.metricsA
        let horizon = SpringSolver.recommendedHorizon(for: paramsA)
        let samplesA = SpringSolver.sampleCurve(params: paramsA, horizon: horizon, steps: 200)
        let samplesB = SpringSolver.sampleCurve(params: paramsB, horizon: horizon, steps: 200)
        let videoDots = viewModel.activeCurveOverlayDots

        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("DISPLACEMENT x(t)")
                    .font(HorologyTypography.sectionLabel)
                    .tracking(0.6)
                    .lineLimit(1)
                    .foregroundColor(theme.inkSecondary)
                Spacer(minLength: 4)
                Text(String(format: "%@ · 0–%.2fs", MetalScopeBackdrop.isHardwareMetalAvailable ? "METAL" : "120 Hz", horizon))
                    .font(HorologyTypography.sectionLabel.monospacedDigit())
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(theme.accent)
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(theme.surface)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.rule).frame(height: 1) }

            GeometryReader { geo in
                let padL: CGFloat = 36
                let padR: CGFloat = 18
                let padT: CGFloat = 24
                let padB: CGFloat = 26
                let plotW = max(10, geo.size.width - padL - padR)
                let plotH = max(10, geo.size.height - padT - padB)
                let minY = -0.10
                let maxY = 1.42

                let xPx: (Double) -> CGFloat = { t in
                    padL + CGFloat(max(0, min(1, t / horizon))) * plotW
                }
                let yPx: (Double) -> CGFloat = { val in
                    let frac = (val - minY) / (maxY - minY)
                    return padT + (1.0 - CGFloat(frac)) * plotH
                }

                let playT = max(0, min(horizon, viewModel.simulation.elapsedTime))
                let playX = xPx(playT)
                let playVal = SpringSolver.state(at: playT, from: 0, velocity: paramsA.initialVelocity, target: 1.0, params: paramsA).position
                let playY = yPx(playVal)

                ZStack(alignment: .topLeading) {
                    // Use live Metal shader backdrop on hardware GPUs; clean RadialGradient fallback on paravirtual/software GPUs
                    if MetalScopeBackdrop.isHardwareMetalAvailable {
                        MetalScopeBackdrop(
                            isDark: theme.isDark,
                            energy: min(1.0, abs(viewModel.simulation.velocityA) / 6.0),
                            zeta: metrics.dampingRatio
                        )
                    } else {
                        RadialGradient(
                            colors: [
                                theme.accent.opacity(theme.isDark ? 0.075 : 0.03),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: max(geo.size.width, geo.size.height) * 0.6
                        )
                    }

                    Canvas { ctx, _ in
                        // Horizontal gridlines
                        for gridVal in [0.0, 0.25, 0.5, 0.75, 1.0, 1.25] {
                            let gy = yPx(gridVal)
                            var p = Path()
                            p.move(to: CGPoint(x: padL, y: gy))
                            p.addLine(to: CGPoint(x: padL + plotW, y: gy))
                            if gridVal == 1.0 {
                                ctx.stroke(p, with: .color(theme.ruleStrong), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            } else {
                                ctx.stroke(p, with: .color(theme.gridLine), lineWidth: 1)
                            }
                        }

                        // Vertical time gridlines
                        let tickCount = 5
                        for i in 0...tickCount {
                            let tx = padL + plotW * CGFloat(i) / CGFloat(tickCount)
                            var p = Path()
                            p.move(to: CGPoint(x: tx, y: padT))
                            p.addLine(to: CGPoint(x: tx, y: padT + plotH))
                            ctx.stroke(p, with: .color(theme.gridLine), lineWidth: 1)
                        }

                        // Ghost B curve
                        if viewModel.compareEnabled {
                            var pb = Path()
                            for (idx, s) in samplesB.enumerated() {
                                let pt = CGPoint(x: xPx(s.time), y: yPx(s.position))
                                if idx == 0 { pb.move(to: pt) } else { pb.addLine(to: pt) }
                            }
                            ctx.stroke(
                                pb,
                                with: .color(theme.ghost.opacity(0.85)),
                                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [5, 4])
                            )
                        }

                        // Primary curve A filled envelope
                        var fillPath = Path()
                        var strokePath = Path()
                        for (idx, s) in samplesA.enumerated() {
                            let pt = CGPoint(x: xPx(s.time), y: yPx(s.position))
                            if idx == 0 {
                                fillPath.move(to: CGPoint(x: pt.x, y: yPx(0.0)))
                                fillPath.addLine(to: pt)
                                strokePath.move(to: pt)
                            } else {
                                fillPath.addLine(to: pt)
                                strokePath.addLine(to: pt)
                            }
                        }
                        if let last = samplesA.last {
                            fillPath.addLine(to: CGPoint(x: xPx(last.time), y: yPx(0.0)))
                            fillPath.closeSubpath()
                        }
                        ctx.fill(
                            fillPath,
                            with: .linearGradient(
                                Gradient(colors: [theme.accent.opacity(theme.isDark ? 0.22 : 0.16), theme.accent.opacity(0.0)]),
                                startPoint: CGPoint(x: 0, y: padT),
                                endPoint: CGPoint(x: 0, y: yPx(0.0))
                            )
                        )
                        ctx.stroke(
                            strokePath,
                            with: .color(theme.accent),
                            style: StrokeStyle(lineWidth: 2.7, lineCap: .round, lineJoin: .round)
                        )

                        // Optional raw video tracked dots when displaying an extracted clip
                        if let dots = videoDots {
                            for d in dots.prefix(120) {
                                let pt = CGPoint(x: xPx(d.time), y: yPx(d.normalizedValue))
                                let dotRect = CGRect(x: pt.x - 2.4, y: pt.y - 2.4, width: 4.8, height: 4.8)
                                ctx.fill(Path(ellipseIn: dotRect), with: .color(theme.brass.opacity(0.92)))
                            }
                        }

                        // Overshoot marker stem
                        if metrics.peakOvershootPercent > 0.25 {
                            let ox = xPx(metrics.peakOvershootTime)
                            let oy = yPx(1.0 + metrics.peakOvershootPercent / 100.0)
                            var stem = Path()
                            stem.move(to: CGPoint(x: ox, y: oy))
                            stem.addLine(to: CGPoint(x: ox, y: yPx(1.0)))
                            ctx.stroke(stem, with: .color(theme.brass), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            let r = CGRect(x: ox - 4.5, y: oy - 4.5, width: 9, height: 9)
                            ctx.fill(Path(ellipseIn: r), with: .color(theme.accent))
                            ctx.stroke(Path(ellipseIn: r), with: .color(theme.scopeWell), lineWidth: 1.8)
                        }

                        // Vertical playhead scrubber
                        var ph = Path()
                        ph.move(to: CGPoint(x: playX, y: padT - 4))
                        ph.addLine(to: CGPoint(x: playX, y: padT + plotH + 2))
                        ctx.stroke(ph, with: .color(theme.ink.opacity(0.75)), lineWidth: 1.2)
                        let pDot = CGRect(x: playX - 4, y: playY - 4, width: 8, height: 8)
                        ctx.fill(Path(ellipseIn: pDot), with: .color(theme.ink))
                    }

                    // Y axis labels
                    Text("1.0")
                        .font(HorologyTypography.axis.monospacedDigit())
                        .foregroundColor(theme.inkTertiary)
                        .position(x: 18, y: yPx(1.0))
                    Text("0.0")
                        .font(HorologyTypography.axis.monospacedDigit())
                        .foregroundColor(theme.inkTertiary)
                        .position(x: 18, y: yPx(0.0))

                    // Peak overshoot callout pill (generous width, strictly clamped inside plot bounds!)
                    if metrics.peakOvershootPercent > 0.25 {
                        let ox = xPx(metrics.peakOvershootTime)
                        let oy = yPx(1.0 + metrics.peakOvershootPercent / 100.0)
                        let textStr = plotW < 260
                            ? String(format: "+%.1f%% @ %dms", metrics.peakOvershootPercent, Int(round(metrics.peakOvershootTime * 1000)))
                            : String(format: "peak +%.2f%% @ %dms", metrics.peakOvershootPercent, Int(round(metrics.peakOvershootTime * 1000)))
                        let pillW: CGFloat = plotW < 260 ? 104 : 154
                        let pillX = min(geo.size.width - pillW * 0.5 - 8, max(padL + pillW * 0.5, ox + pillW * 0.52))
                        let pillY = max(16, oy - 16)
                        Text(textStr)
                            .font(.system(size: plotW < 260 ? 9 : 10, weight: .medium, design: .monospaced).monospacedDigit())
                            .lineLimit(1)
                            .foregroundColor(theme.isDark ? theme.ink : Color(hex: 0xFAF8F3))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(theme.isDark ? theme.surfaceSecondary : theme.ink)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.isDark ? theme.ruleStrong : .clear, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .position(x: pillX, y: pillY)
                    }

                    // X time labels (skip alternating ticks on tiny widths to avoid crowding)
                    ForEach(0...5, id: \.self) { i in
                        if plotW >= 240 || i % 2 == 0 || i == 5 {
                            let tVal = horizon * Double(i) / 5.0
                            let lbl = tVal >= 1.0 ? String(format: "%.1fs", tVal) : "\(Int(round(tVal * 1000)))ms"
                            Text(lbl)
                                .font(.system(size: 9.5, design: .monospaced).monospacedDigit())
                                .lineLimit(1)
                                .fixedSize()
                                .foregroundColor(theme.inkTertiary)
                                .position(x: min(geo.size.width - 18, max(18, xPx(tVal))), y: geo.size.height - 12)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let f = max(0, min(1, (gesture.location.x - padL) / plotW))
                            viewModel.simulation.scrub(to: f * horizon, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                        }
                )
            }
            .background(theme.scopeWell)
        }
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Displacement waveform scope")
        .accessibilityValue(String(format: "Peak overshoot %.1f percent, settling %.0f milliseconds", metrics.peakOvershootPercent, metrics.settlingTime * 1000))
    }
}

private struct PhasePortraitCard: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    var body: some View {
        let paramsA = viewModel.paramsA
        let paramsB = viewModel.paramsB
        let horizon = SpringSolver.recommendedHorizon(for: paramsA) * 1.4
        let samplesA = SpringSolver.sampleCurve(params: paramsA, horizon: horizon, steps: 260)
        let samplesB = SpringSolver.sampleCurve(params: paramsB, horizon: horizon, steps: 220)
        let liveTrail = viewModel.simulation.phaseTrailA
        let peakV = max(3.0, max(samplesA.map { abs($0.velocity) }.max() ?? 4.0, liveTrail.map { abs($0.velocity) }.max() ?? 0.0))

        VStack(spacing: 0) {
            HStack {
                Text("PHASE PORTRAIT (x vs v)")
                    .font(HorologyTypography.sectionLabel)
                    .tracking(0.6)
                    .lineLimit(1)
                    .foregroundColor(theme.inkSecondary)
                Spacer(minLength: 4)
                let showLiveBadge = (viewModel.simulation.interruptCount > 0 && liveTrail.count > 2)
                Text(showLiveBadge ? "LIVE TRAIL" : "ATTRACTOR")
                    .font(HorologyTypography.sectionLabel)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(showLiveBadge ? theme.accent : theme.brass)
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(theme.surface)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.rule).frame(height: 1) }

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let restX = w * 0.66
                let restY = h * 0.54
                let scaleX = (w * 0.52)
                let scaleY = (h * 0.38) / CGFloat(peakV)

                let px: (Double) -> CGFloat = { x in
                    restX + CGFloat(x - 1.0) * scaleX
                }
                let py: (Double) -> CGFloat = { v in
                    restY - CGFloat(v) * scaleY
                }

                ZStack {
                    Canvas { ctx, size in
                        // Axes
                        var axH = Path()
                        axH.move(to: CGPoint(x: 12, y: restY))
                        axH.addLine(to: CGPoint(x: size.width - 12, y: restY))
                        ctx.stroke(axH, with: .color(theme.gridLine), lineWidth: 1)

                        var axV = Path()
                        axV.move(to: CGPoint(x: restX, y: 18))
                        axV.addLine(to: CGPoint(x: restX, y: size.height - 14))
                        ctx.stroke(axV, with: .color(theme.gridLine), lineWidth: 1)

                        // Concentric equilibrium rings
                        for r in [min(w, h) * 0.17, min(w, h) * 0.34] {
                            let rect = CGRect(x: restX - r, y: restY - r, width: r * 2, height: r * 2)
                            ctx.stroke(Path(ellipseIn: rect), with: .color(theme.gridLine), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        }

                        // Ghost B phase curve
                        if viewModel.compareEnabled {
                            var pb = Path()
                            for (i, s) in samplesB.enumerated() {
                                let pt = CGPoint(x: px(s.position), y: py(s.velocity))
                                if i == 0 { pb.move(to: pt) } else { pb.addLine(to: pt) }
                            }
                            ctx.stroke(pb, with: .color(theme.ghost.opacity(0.68)), style: StrokeStyle(lineWidth: 1.7, dash: [4, 4]))
                        }

                        // Primary phase spiral A (analytical reference, dimmed subtly when live kinked interruption trail is active)
                        let hasLiveInterruptTrail = (viewModel.simulation.interruptCount > 0 && liveTrail.count > 2)
                        var pa = Path()
                        for (i, s) in samplesA.enumerated() {
                            let pt = CGPoint(x: px(s.position), y: py(s.velocity))
                            if i == 0 { pa.move(to: pt) } else { pa.addLine(to: pt) }
                        }
                        ctx.stroke(pa, with: .color(theme.accent.opacity(hasLiveInterruptTrail ? 0.32 : 1.0)), style: StrokeStyle(lineWidth: hasLiveInterruptTrail ? 1.8 : 2.7, lineCap: .round, lineJoin: .round))

                        // Live interrupted trajectory trail (reveals exact kinked C¹ velocity jump!)
                        if hasLiveInterruptTrail {
                            var lt = Path()
                            for (i, s) in liveTrail.enumerated() {
                                let pt = CGPoint(x: px(s.position), y: py(s.velocity))
                                if i == 0 { lt.move(to: pt) } else { lt.addLine(to: pt) }
                            }
                            ctx.stroke(lt, with: .color(theme.brass), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        }

                        // Origin marker (0, v0)
                        let origRect = CGRect(x: px(0) - 4, y: py(paramsA.initialVelocity) - 4, width: 8, height: 8)
                        ctx.fill(Path(ellipseIn: origRect), with: .color(theme.ink))

                        // Equilibrium attractor rest pin (1, 0)
                        let restRect = CGRect(x: restX - 4.8, y: restY - 4.8, width: 9.6, height: 9.6)
                        ctx.fill(Path(ellipseIn: restRect), with: .color(theme.brass))
                        ctx.stroke(Path(ellipseIn: restRect), with: .color(theme.scopeWell), lineWidth: 1.5)

                        // Live animated bead on phase spiral
                        let liveX = px(viewModel.simulation.positionA)
                        let liveY = py(viewModel.simulation.velocityA)
                        let bead = CGRect(x: liveX - 5.5, y: liveY - 5.5, width: 11, height: 11)
                        ctx.fill(Path(ellipseIn: bead), with: .color(theme.accent))
                        ctx.stroke(Path(ellipseIn: bead), with: .color(theme.scopeWell), lineWidth: 1.8)
                    }

                    Text("x=0")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(theme.inkTertiary)
                        .position(x: max(22, px(0) + 2), y: restY + 14)

                    Text("rest (1,0)")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(theme.brass)
                        .position(x: min(w - 36, restX + 36), y: restY + 14)

                    Text("+v velocity")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(theme.inkTertiary)
                        .position(x: restX, y: 12)
                }
            }
            .background(theme.scopeWell)
        }
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Phase portrait attractor graph")
        .accessibilityValue("Plots displacement against velocity spiraling to equilibrium.")
    }
}
