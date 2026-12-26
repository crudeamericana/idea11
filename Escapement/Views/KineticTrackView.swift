import SwiftUI

struct KineticTrackView: View {
    @Bindable var viewModel: BenchViewModel
    let theme: HorologyTheme

    @State private var dragStartX: Double? = nil

    var body: some View {
        let sim = viewModel.simulation
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let rulerH: CGFloat = 24
            let trackH = h - rulerH
            let padLeft: CGFloat = 56
            let padRight: CGFloat = 196
            let travelSpan = max(120, w - padLeft - padRight)

            let originX = padLeft
            let targetX = padLeft + CGFloat(sim.target) * travelSpan
            let posAX = padLeft + CGFloat(sim.positionA) * travelSpan
            let posBX = padLeft + CGFloat(sim.positionB) * travelSpan

            let laneAY: CGFloat = viewModel.compareEnabled ? trackH * 0.34 : trackH * 0.50
            let laneBY: CGFloat = trackH * 0.72

            ZStack(alignment: .topLeading) {
                // Drafting grid
                Canvas { ctx, size in
                    let stepX: CGFloat = 48
                    var x: CGFloat = stepX
                    while x < size.width {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: trackH))
                        ctx.stroke(p, with: .color(theme.gridLine), lineWidth: 1)
                        x += stepX
                    }
                    // Center lane divider when comparing A/B
                    if viewModel.compareEnabled {
                        var div = Path()
                        div.move(to: CGPoint(x: 0, y: trackH * 0.53))
                        div.addLine(to: CGPoint(x: size.width, y: trackH * 0.53))
                        ctx.stroke(div, with: .color(theme.ruleStrong.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    // Origin vertical pin
                    var orig = Path()
                    orig.move(to: CGPoint(x: originX, y: 26))
                    orig.addLine(to: CGPoint(x: originX, y: trackH - 12))
                    ctx.stroke(orig, with: .color(theme.ruleStrong), lineWidth: 1)

                    // Target vertical dashed pin
                    var tgt = Path()
                    tgt.move(to: CGPoint(x: targetX, y: 22))
                    tgt.addLine(to: CGPoint(x: targetX, y: trackH - 6))
                    ctx.stroke(tgt, with: .color(theme.accent.opacity(0.85)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))

                    // Motion trail A
                    var trailA = Path()
                    trailA.move(to: CGPoint(x: originX, y: laneAY))
                    trailA.addLine(to: CGPoint(x: max(originX, posAX + 12), y: laneAY))
                    ctx.stroke(
                        trailA,
                        with: .linearGradient(
                            Gradient(colors: [theme.accent.opacity(0.08), theme.accent.opacity(0.75)]),
                            startPoint: CGPoint(x: originX, y: laneAY),
                            endPoint: CGPoint(x: max(originX + 1, posAX + 12), y: laneAY)
                        ),
                        lineWidth: 2
                    )

                    if viewModel.compareEnabled {
                        var trailB = Path()
                        trailB.move(to: CGPoint(x: originX, y: laneBY))
                        trailB.addLine(to: CGPoint(x: max(originX, posBX + 12), y: laneBY))
                        ctx.stroke(
                            trailB,
                            with: .linearGradient(
                                Gradient(colors: [theme.ghost.opacity(0.06), theme.ghost.opacity(0.60)]),
                                startPoint: CGPoint(x: originX, y: laneBY),
                                endPoint: CGPoint(x: max(originX + 1, posBX + 12), y: laneBY)
                            ),
                            lineWidth: 1.8
                        )
                    }
                }

                // Top-left interactive hint pill + idiom badge
                HStack(spacing: 8) {
                    Text("Space to interrupt mid-flight · Drag specimen to fling")
                        .font(HorologyTypography.axis)
                        .foregroundColor(theme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.rule, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .padding(.leading, 14)
                .padding(.top, 10)

                // Target label pinned near top of target line
                Text(String(format: "x = %.2f target", sim.target))
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.accent)
                    .position(x: min(w - 64, max(64, targetX + 52)), y: 14)

                // Specimen A (upper lane)
                specimenView(
                    label: "A · \(shortName(viewModel.activePresetName))",
                    position: sim.positionA,
                    velocity: sim.velocityA,
                    isPrimary: true,
                    idiom: viewModel.selectedIdiom
                )
                .position(x: max(92, min(w - 86, posAX + 78)), y: laneAY)
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { gesture in
                            let u = Double((gesture.location.x - padLeft) / travelSpan)
                            if dragStartX == nil { dragStartX = u }
                            sim.setManualDrag(position: u, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                        }
                        .onEnded { gesture in
                            dragStartX = nil
                            let predictedDelta = Double(gesture.predictedEndTranslation.width - gesture.translation.width) / Double(travelSpan)
                            let injectedVel = max(-10.0, min(10.0, predictedDelta * 4.0))
                            let targetPos = sim.positionA >= 0.45 ? 1.0 : 0.0
                            sim.retarget(to: targetPos, injectedVelocityA: injectedVel, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                            viewModel.haptics.triggerDetent()
                        }
                )

                // Specimen B (cleanly separated lower lane)
                if viewModel.compareEnabled {
                    specimenView(
                        label: "B · \(shortName(viewModel.ghostPresetName))",
                        position: sim.positionB,
                        velocity: sim.velocityB,
                        isPrimary: false,
                        idiom: viewModel.selectedIdiom
                    )
                    .position(x: max(92, min(w - 86, posBX + 78)), y: laneBY)
                }

                // Bottom millimeter vernier ruler
                VStack(spacing: 0) {
                    Spacer()
                    HStack {
                        ForEach(["0.00", "0.25", "0.50", "0.75", "1.00 (TARGET)", "1.20"], id: \.self) { mark in
                            Text(mark)
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundColor(theme.inkTertiary)
                            if mark != "1.20" { Spacer() }
                        }
                    }
                    .padding(.horizontal, 20)
                    .frame(height: rulerH)
                    .background(theme.background.opacity(0.88))
                    .overlay(alignment: .top) {
                        Rectangle().fill(theme.rule).frame(height: 1)
                    }
                }
            }
            .frame(width: w, height: h)
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.interruptOrReplay()
            }
        }
        .background(theme.scopeWell)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kinetic Spring Track")
        .accessibilityValue(String(format: "Specimen A at %.3f, target %.2f", sim.positionA, sim.target))
        .accessibilityHint("Click or press Space to interrupt and reverse the spring mid-flight.")
    }

    @ViewBuilder
    private func specimenView(
        label: String,
        position: Double,
        velocity: Double,
        isPrimary: Bool,
        idiom: SpecimenIdiom
    ) -> some View {
        let radius: CGFloat = {
            switch idiom {
            case .card: return 10
            case .sheet: return 14
            case .drawer: return 4
            case .pill: return 26
            case .pendulum: return 26
            }
        }()
        let w: CGFloat = (idiom == .pendulum) ? 148 : 168
        let h: CGFloat = (idiom == .sheet) ? 58 : 50

        let bg = isPrimary ? (theme.isDark ? theme.surfaceSecondary : theme.ink) : theme.ghostSoft
        let strokeColor = isPrimary ? (theme.isDark ? theme.accent : Color.white.opacity(0.10)) : theme.ghost
        let textColor = isPrimary ? (theme.isDark ? theme.ink : Color(hex: 0xFAF8F3)) : theme.ghost
        let dotColor = isPrimary ? theme.accent : theme.ghost

        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Circle().fill(dotColor).frame(width: 6.5, height: 6.5)
                    Text(label)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                        .foregroundColor(isPrimary ? (theme.isDark ? theme.accent : Color(hex: 0xFAF8F3).opacity(0.75)) : theme.ghost)
                }
                Text(String(format: "x = %.3f", position))
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced).monospacedDigit())
                    .foregroundColor(textColor)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(String(format: "v = %+.2f", velocity))
                    .font(.system(size: 10, design: .monospaced).monospacedDigit())
                    .foregroundColor(isPrimary ? Color(hex: 0xFF9C7E) : theme.ghost.opacity(0.85))
                Text(idiom == .pendulum ? "bob" : "120 Hz")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(isPrimary ? textColor.opacity(0.55) : theme.ghost.opacity(0.65))
            }
        }
        .padding(.horizontal, 12)
        .frame(width: w, height: h)
        .background(RoundedRectangle(cornerRadius: radius).fill(bg))
        .overlay(RoundedRectangle(cornerRadius: radius).stroke(strokeColor, lineWidth: isPrimary ? 1.3 : 1.4))
        .shadow(color: isPrimary ? (theme.isDark ? theme.accent.opacity(0.18) : Color.black.opacity(0.16)) : .clear, radius: 10, y: 4)
    }

    private func shortName(_ name: String) -> String {
        let up = name.uppercased()
        return up.count > 10 ? String(up.prefix(10)) : up
    }
}
