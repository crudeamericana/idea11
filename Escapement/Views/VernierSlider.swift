import SwiftUI

struct VernierSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let unit: String
    let precision: Int
    let defaultValue: Double
    let accentColor: Color
    let theme: HorologyTheme
    var onCommit: (() -> Void)? = nil
    var onTick: (() -> Void)? = nil

    @State private var isEditingText = false
    @State private var draftText = ""
    @State private var lastTickBucket = -1
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(HorologyTypography.body)
                    .foregroundColor(theme.ink)
                Spacer()
                if isEditingText {
                    TextField("", text: $draftText)
                        .textFieldStyle(.plain)
                        .font(HorologyTypography.readout)
                        .foregroundColor(accentColor)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 78)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.background)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(accentColor, lineWidth: 1))
                        .focused($fieldFocused)
                        .onSubmit(commitText)
                        .onExitCommand { isEditingText = false }
                } else {
                    Button {
                        draftText = String(format: "%.\(precision)f", value)
                        isEditingText = true
                        fieldFocused = true
                    } label: {
                        Text(formattedValue)
                            .font(HorologyTypography.readout.monospacedDigit())
                            .foregroundColor(value == defaultValue ? theme.ink : accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("Click to type an exact value")
                }
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let fraction = normalizedFraction
                let thumbX = width * fraction

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(theme.background)
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(theme.rule, lineWidth: 1)

                    // Milled vernier ticks
                    Canvas { ctx, size in
                        let tickSpacing: CGFloat = 12
                        var x: CGFloat = tickSpacing
                        while x < size.width - 1 {
                            let isMajor = Int(round(x / tickSpacing)) % 5 == 0
                            let tickTop: CGFloat = isMajor ? 2 : 5
                            let tickBottom: CGFloat = size.height - (isMajor ? 2 : 5)
                            var p = Path()
                            p.move(to: CGPoint(x: x, y: tickTop))
                            p.addLine(to: CGPoint(x: x, y: tickBottom))
                            ctx.stroke(
                                p,
                                with: .color(theme.ruleStrong.opacity(isMajor ? 0.72 : 0.42)),
                                lineWidth: 1
                            )
                            x += tickSpacing
                        }
                    }

                    // Active fill + vertical hairline edge
                    RoundedRectangle(cornerRadius: 4)
                        .fill(accentColor.opacity(theme.isDark ? 0.16 : 0.12))
                        .frame(width: max(0, thumbX))

                    // Tactile vernier needle
                    RoundedRectangle(cornerRadius: 2)
                        .fill(accentColor)
                        .frame(width: 4, height: geo.size.height - 6)
                        .offset(x: max(2, min(width - 6, thumbX - 2)))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let f = max(0, min(1, gesture.location.x / width))
                            let next = range.lowerBound + f * (range.upperBound - range.lowerBound)
                            let snapped = (next * 100.0).rounded() / 100.0
                            let bucket = Int((f * 20.0).rounded())
                            if bucket != lastTickBucket {
                                lastTickBucket = bucket
                                onTick?()
                            }
                            value = min(range.upperBound, max(range.lowerBound, snapped))
                        }
                        .onEnded { _ in
                            lastTickBucket = -1
                            onCommit?()
                        }
                )
                .simultaneousGesture(
                    TapGesture(count: 2).onEnded {
                        value = defaultValue
                        onTick?()
                        onCommit?()
                    }
                )
            }
            .frame(height: 26)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(formattedValue)
            .accessibilityAdjustableAction { direction in
                let step = (range.upperBound - range.lowerBound) / 50.0
                switch direction {
                case .increment: value = min(range.upperBound, value + step)
                case .decrement: value = max(range.lowerBound, value - step)
                @unknown default: break
                }
                onCommit?()
            }
        }
    }

    private var normalizedFraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 1e-9 else { return 0 }
        return max(0, min(1, (value - range.lowerBound) / span))
    }

    private var formattedValue: String {
        let prefix = (range.lowerBound < 0 && value > 0.0005) ? "+" : ""
        let num = String(format: "%.\(precision)f", value)
        return unit.isEmpty ? "\(prefix)\(num)" : "\(prefix)\(num) \(unit)"
    }

    private func commitText() {
        let cleaned = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let parsed = Double(cleaned), parsed.isFinite {
            value = min(range.upperBound, max(range.lowerBound, parsed))
            onCommit?()
        }
        isEditingText = false
    }
}
