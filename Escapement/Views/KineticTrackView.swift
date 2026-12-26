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
            let padLeft: CGFloat = 24
            let specimenHalfW: CGFloat = viewModel.selectedIdiom == .pendulum ? 34 : 98
            let travelOriginX = padLeft + specimenHalfW
            let travelEndX = max(travelOriginX + 110, w - 82 - specimenHalfW)
            let spanForOne = max(110, (travelEndX - travelOriginX) / 1.18)

            let originX = travelOriginX
            let targetX = travelOriginX + CGFloat(sim.target) * spanForOne
            let posAX = travelOriginX + CGFloat(sim.positionA) * spanForOne
            let posBX = travelOriginX + CGFloat(sim.positionB) * spanForOne

            let laneAY: CGFloat = viewModel.compareEnabled ? trackH * 0.40 : trackH * 0.56
            let laneBY: CGFloat = trackH * 0.77
            let isPendulum = (viewModel.selectedIdiom == .pendulum)

            ZStack(alignment: .topLeading) {
                // Drafting grid + origin/target pins + trails (strictly behind specimens)
                Canvas { ctx, size in
                    if isPendulum {
                        // Articulated horological balance-wheel arc & pivot struts (no linear grid clutter!)
                        let pivotAX = viewModel.compareEnabled ? w * 0.34 : w * 0.50
                        let pivotBX = w * 0.68
                        let pivotY: CGFloat = 34
                        let armLen = max(62, trackH - 58)

                        drawPendulumArm(ctx: &ctx, pivot: CGPoint(x: pivotAX, y: pivotY), armLen: armLen, position: sim.positionA, target: sim.target, color: theme.accent, isPrimary: true)
                        if viewModel.compareEnabled {
                            drawPendulumArm(ctx: &ctx, pivot: CGPoint(x: pivotBX, y: pivotY), armLen: armLen, position: sim.positionB, target: sim.target, color: theme.ghost, isPrimary: false)
                        }
                    } else {
                        let marks: [Double] = spanForOne < 240 ? [0.0, 0.50, 1.0] : [0.0, 0.25, 0.50, 0.75, 1.0, 1.20]
                        for m in marks {
                            let mx = travelOriginX + CGFloat(m) * spanForOne
                            guard mx >= 8 && mx <= size.width - 8 else { continue }
                            var p = Path()
                            p.move(to: CGPoint(x: mx, y: 0))
                            p.addLine(to: CGPoint(x: mx, y: trackH))
                            ctx.stroke(p, with: .color(m == 0.0 || m == 1.0 ? theme.ruleStrong.opacity(0.65) : theme.gridLine), lineWidth: 1)
                        }

                        // Center lane divider when comparing A/B
                        if viewModel.compareEnabled {
                            var div = Path()
                            div.move(to: CGPoint(x: 0, y: trackH * 0.585))
                            div.addLine(to: CGPoint(x: size.width, y: trackH * 0.585))
                            ctx.stroke(div, with: .color(theme.ruleStrong.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        }

                        // Target vertical dashed pin (exact x = sim.target coordinate)
                        var tgt = Path()
                        tgt.move(to: CGPoint(x: targetX, y: 28))
                        tgt.addLine(to: CGPoint(x: targetX, y: trackH - 4))
                        ctx.stroke(tgt, with: .color(theme.accent.opacity(0.82)), style: StrokeStyle(lineWidth: 1.3, dash: [4, 3]))

                        // Motion trail A
                        let endAX = posAX
                        let startAX = min(originX, endAX)
                        var trailA = Path()
                        trailA.move(to: CGPoint(x: startAX, y: laneAY))
                        trailA.addLine(to: CGPoint(x: max(originX, endAX), y: laneAY))
                        ctx.stroke(
                            trailA,
                            with: .linearGradient(
                                Gradient(colors: [theme.accent.opacity(0.10), theme.accent.opacity(0.78)]),
                                startPoint: CGPoint(x: originX, y: laneAY),
                                endPoint: CGPoint(x: max(originX + 1, endAX), y: laneAY)
                            ),
                            lineWidth: 2.2
                        )

                        if viewModel.compareEnabled {
                            let endBX = posBX
                            let startBX = min(originX, endBX)
                            var trailB = Path()
                            trailB.move(to: CGPoint(x: startBX, y: laneBY))
                            trailB.addLine(to: CGPoint(x: max(originX, endBX), y: laneBY))
                            ctx.stroke(
                                trailB,
                                with: .linearGradient(
                                    Gradient(colors: [theme.ghost.opacity(0.08), theme.ghost.opacity(0.65)]),
                                    startPoint: CGPoint(x: originX, y: laneBY),
                                    endPoint: CGPoint(x: max(originX + 1, endBX), y: laneBY)
                                ),
                                lineWidth: 1.9
                            )
                        }
                    }
                }

                // Top header bar inside track: left hint pill, right target readout (NEVER overlap!)
                HStack(spacing: 8) {
                    Text(isPendulum ? "Space to interrupt · Horological balance pendulum" : "Space to interrupt mid-flight · Drag specimen to fling")
                        .font(HorologyTypography.axis)
                        .foregroundColor(theme.inkSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.rule, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 4))

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Button {
                            viewModel.interruptOrReplay()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: sim.isAnimating ? "bolt.horizontal.fill" : "play.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(sim.isAnimating ? "Interrupt" : (sim.target > 0.5 ? "Reverse" : "Trigger"))
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Space")
                                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 0.5)
                                    .background(Color.white.opacity(theme.isDark ? 0.16 : 0.22))
                                    .clipShape(RoundedRectangle(cornerRadius: 2.5))
                            }
                            .foregroundColor(theme.isDark ? Color(hex: 0x111214) : Color(hex: 0xFAF8F3))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .help("Fire or interrupt the spring mid-flight preserving momentum (Space / ⌘↩)")

                        HStack(spacing: 5) {
                            Circle().fill(theme.accent).frame(width: 5.5, height: 5.5)
                            Text(String(format: isPendulum ? "target %.0f°" : "target x = %.2f", isPendulum ? (-35.0 + sim.target * 70.0) : sim.target))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced).monospacedDigit())
                                .foregroundColor(theme.accent)
                                .lineLimit(1)
                        }
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(theme.accentSoft)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.accent.opacity(0.35), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 9)

                if isPendulum {
                    let pivotAX = viewModel.compareEnabled ? w * 0.34 : w * 0.50
                    let pivotBX = w * 0.68
                    let pivotY: CGFloat = 34
                    let armLen = max(62, trackH - 58)
                    let maxRad = 35.0 * Double.pi / 180.0
                    let angleA = -maxRad + sim.positionA * (2.0 * maxRad)
                    let angleB = -maxRad + sim.positionB * (2.0 * maxRad)
                    let bobAX = pivotAX + sin(angleA) * armLen
                    let bobAY = pivotY + cos(angleA) * armLen
                    let bobBX = pivotBX + sin(angleB) * armLen
                    let bobBY = pivotY + cos(angleB) * armLen

                    pendulumBob(label: "A", position: sim.positionA, velocity: sim.velocityA, isPrimary: true)
                        .position(x: bobAX, y: bobAY)
                    if viewModel.compareEnabled {
                        pendulumBob(label: "B", position: sim.positionB, velocity: sim.velocityB, isPrimary: false)
                            .position(x: bobBX, y: bobBY)
                    }
                } else {
                    // Specimen B (lower lane, opaque fill so target dashed line never bleeds through text)
                    if viewModel.compareEnabled {
                        specimenView(
                            tag: "B",
                            name: shortName(viewModel.ghostPresetName),
                            position: sim.positionB,
                            velocity: sim.velocityB,
                            isPrimary: false,
                            idiom: viewModel.selectedIdiom
                        )
                        .position(x: max(specimenHalfW + 8, min(w - specimenHalfW - 8, posBX)), y: laneBY)
                    }

                    // Specimen A (upper lane, draggable with velocity fling injection)
                    specimenView(
                        tag: "A",
                        name: shortName(viewModel.activePresetName),
                        position: sim.positionA,
                        velocity: sim.velocityA,
                        isPrimary: true,
                        idiom: viewModel.selectedIdiom
                    )
                    .position(x: max(specimenHalfW + 8, min(w - specimenHalfW - 8, posAX)), y: laneAY)
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { gesture in
                                let u = Double((gesture.location.x - travelOriginX) / spanForOne)
                                if dragStartX == nil { dragStartX = u }
                                sim.setManualDrag(position: u, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                            }
                            .onEnded { gesture in
                                dragStartX = nil
                                let predictedDelta = Double(gesture.predictedEndTranslation.width - gesture.translation.width) / Double(spanForOne)
                                let injectedVel = max(-10.0, min(10.0, predictedDelta * 4.0))
                                let targetPos = sim.positionA >= 0.45 ? 1.0 : 0.0
                                sim.retarget(to: targetPos, injectedVelocityA: injectedVel, paramsA: viewModel.paramsA, paramsB: viewModel.paramsB)
                                viewModel.haptics.triggerDetent()
                            }
                    )
                }

                // Bottom ruler: angular dial in Pendulum mode, coordinate vernier ruler otherwise
                VStack(spacing: 0) {
                    Spacer()
                    if isPendulum {
                        HStack {
                            Text("-35° ORIGIN")
                            Spacer()
                            Text("0° VERTICAL")
                            Spacer()
                            Text("+35° TARGET")
                                .foregroundColor(theme.accent)
                        }
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.inkTertiary)
                        .padding(.horizontal, 24)
                        .frame(height: rulerH)
                        .background(theme.background.opacity(0.92))
                        .overlay(alignment: .top) {
                            Rectangle().fill(theme.rule).frame(height: 1)
                        }
                    } else {
                        let rulerMarks: [(Double, String)] = spanForOne < 240
                            ? [(0.0, "0.00"), (0.50, "0.50"), (1.0, "1.00")]
                            : [(0.0, "0.00"), (0.25, "0.25"), (0.50, "0.50"), (0.75, "0.75"), (1.0, "1.00 TARGET"), (1.20, "1.20")]
                        ZStack(alignment: .leading) {
                            theme.background.opacity(0.92)
                            Rectangle().fill(theme.rule).frame(height: 1).frame(maxHeight: .infinity, alignment: .top)
                            ForEach(rulerMarks, id: \.0) { mark, label in
                                let mx = travelOriginX + CGFloat(mark) * spanForOne
                                if mx >= 24 && mx <= w - 24 {
                                    Text(label)
                                        .font(.system(size: 9, weight: mark == 1.0 ? .semibold : .regular, design: .monospaced))
                                        .foregroundColor(mark == 1.0 ? theme.accent : theme.inkTertiary)
                                        .fixedSize()
                                        .position(x: mx, y: rulerH * 0.52)
                                }
                            }
                        }
                        .frame(height: rulerH)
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

    private func drawPendulumArm(
        ctx: inout GraphicsContext,
        pivot: CGPoint,
        armLen: CGFloat,
        position: Double,
        target: Double,
        color: Color,
        isPrimary: Bool
    ) {
        let maxRad = 35.0 * Double.pi / 180.0
        let startAngle = Angle.radians(Double.pi * 0.5 - maxRad)
        let endAngle = Angle.radians(Double.pi * 0.5 + maxRad)
        var arc = Path()
        arc.addArc(center: pivot, radius: armLen, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        ctx.stroke(arc, with: .color(color.opacity(0.24)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

        // Subtle brass tick marks at origin (0.0), mid (0.5), and target on the arc
        for (mark, isTgt) in [(0.0, false), (0.5, false), (target, true)] {
            let tAngle = -maxRad + mark * (2.0 * maxRad)
            let inner = CGPoint(x: pivot.x + sin(tAngle) * (armLen - 7), y: pivot.y + cos(tAngle) * (armLen - 7))
            let outer = CGPoint(x: pivot.x + sin(tAngle) * (armLen + 7), y: pivot.y + cos(tAngle) * (armLen + 7))
            var tick = Path()
            tick.move(to: inner)
            tick.addLine(to: outer)
            ctx.stroke(tick, with: .color(isTgt ? theme.accent : theme.brass.opacity(0.65)), lineWidth: isTgt ? 2.0 : 1.2)
        }

        let theta = -maxRad + position * (2.0 * maxRad)
        let bob = CGPoint(x: pivot.x + sin(theta) * armLen, y: pivot.y + cos(theta) * armLen)
        var arm = Path()
        arm.move(to: pivot)
        arm.addLine(to: bob)
        ctx.stroke(arm, with: .color(color.opacity(isPrimary ? 0.9 : 0.65)), lineWidth: isPrimary ? 2.4 : 1.8)

        let pin = CGRect(x: pivot.x - 4.5, y: pivot.y - 4.5, width: 9, height: 9)
        ctx.fill(Path(ellipseIn: pin), with: .color(isPrimary ? theme.brass : theme.ghost))
        ctx.stroke(Path(ellipseIn: pin), with: .color(theme.scopeWell), lineWidth: 1.5)
    }

    private func pendulumBob(label: String, position: Double, velocity: Double, isPrimary: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isPrimary ? (theme.isDark ? Color(hex: 0x221A17) : theme.ink) : (theme.isDark ? Color(hex: 0x162235) : Color(hex: 0xEDF3FD)))
                .frame(width: 48, height: 48)
            Circle()
                .stroke(isPrimary ? theme.brass : theme.ghost, lineWidth: isPrimary ? 2.2 : 1.6)
                .frame(width: 48, height: 48)
            VStack(spacing: 1) {
                Text(label)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(isPrimary ? theme.accent : theme.ghost)
                Text(String(format: "%.2f", position))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced).monospacedDigit())
                    .foregroundColor(isPrimary ? (theme.isDark ? theme.ink : Color(hex: 0xFAF8F3)) : theme.ghost)
            }
        }
        .shadow(color: Color.black.opacity(isPrimary ? 0.25 : 0.08), radius: 8, y: 3)
    }

    @ViewBuilder
    private func specimenView(
        tag: String,
        name: String,
        position: Double,
        velocity: Double,
        isPrimary: Bool,
        idiom: SpecimenIdiom
    ) -> some View {
        let speedStretch = CGFloat(min(10.0, abs(velocity) * 1.4))
        let baseW: CGFloat = (idiom == .pill) ? 198 + speedStretch : 196
        let baseH: CGFloat = (idiom == .sheet) ? 58 : (idiom == .pill ? 44 : 50)
        let radius: CGFloat = {
            switch idiom {
            case .card: return 9
            case .sheet: return 12
            case .drawer: return 4
            case .pill: return 22
            case .pendulum: return 22
            }
        }()

        // Strictly opaque surface so target line never bleeds through text!
        let bg = isPrimary
            ? (theme.isDark ? Color(hex: 0x202227) : theme.ink)
            : (theme.isDark ? Color(hex: 0x132033) : Color(hex: 0xEDF3FD))
        let strokeColor = isPrimary ? (theme.isDark ? theme.accent : Color.white.opacity(0.14)) : theme.ghost
        let textColor = isPrimary ? (theme.isDark ? theme.ink : Color(hex: 0xFAF8F3)) : theme.ghost
        let velColor = isPrimary ? Color(hex: 0xFF9C7E) : theme.ghost.opacity(0.88)
        let dotColor = isPrimary ? theme.accent : theme.ghost

        VStack(spacing: 0) {
            if idiom == .sheet {
                HStack(spacing: 4) {
                    Circle().fill(Color(hex: 0xFF5F57)).frame(width: 5, height: 5)
                    Circle().fill(Color(hex: 0xFEBC2E)).frame(width: 5, height: 5)
                    Circle().fill(Color(hex: 0x28C840)).frame(width: 5, height: 5)
                    Spacer()
                    Text("SHEET")
                        .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(textColor.opacity(0.45))
                }
                .padding(.horizontal, 10)
                .frame(height: 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strokeColor.opacity(0.22)).frame(height: 0.75)
                }
            }

            HStack(spacing: 8) {
                if idiom == .drawer {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(dotColor.opacity(0.75))
                        .frame(width: 3, height: 28)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Circle().fill(dotColor).frame(width: 6, height: 6)
                        Text("\(tag) · \(name)")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .foregroundColor(isPrimary ? (theme.isDark ? theme.accent : Color(hex: 0xFAF8F3).opacity(0.78)) : theme.ghost)
                    }
                    Text(String(format: "x = %.3f", position))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced).monospacedDigit())
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundColor(textColor)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(String(format: "v %+.2f", velocity))
                        .font(.system(size: 10, weight: .medium, design: .monospaced).monospacedDigit())
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundColor(velColor)
                    Text(idiom.rawValue.uppercased())
                        .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundColor(textColor.opacity(0.55))
                }
            }
            .padding(.horizontal, 11)
            .frame(maxHeight: .infinity)
        }
        .frame(width: baseW, height: baseH)
        .background(RoundedRectangle(cornerRadius: radius).fill(bg))
        .overlay(RoundedRectangle(cornerRadius: radius).stroke(strokeColor, lineWidth: isPrimary ? 1.3 : 1.4))
        .scaleEffect(x: 1.0 + min(0.025, abs(velocity) * 0.004), y: 1.0 - min(0.02, abs(velocity) * 0.003))
        .shadow(color: isPrimary ? (theme.isDark ? theme.accent.opacity(0.18) : Color.black.opacity(0.18)) : Color.black.opacity(0.06), radius: idiom == .sheet ? 14 : 9, y: idiom == .sheet ? 6 : 3)
    }

    private func shortName(_ name: String) -> String {
        let cleaned = name.replacingOccurrences(of: ".mov", with: "").replacingOccurrences(of: ".mp4", with: "")
        let up = cleaned.uppercased()
        return up.count > 14 ? String(up.prefix(14)) : up
    }
}
