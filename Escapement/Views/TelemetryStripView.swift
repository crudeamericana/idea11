import SwiftUI

struct TelemetryStripView: View {
    let metrics: SpringMetrics
    let theme: HorologyTheme

    var body: some View {
        HStack(spacing: 0) {
            MetricCell(
                label: "SETTLING (1%)",
                compactLabel: "SETTLE",
                value: "\(Int(round(metrics.settlingTime * 1000))) ms",
                valueColor: theme.ink,
                theme: theme
            )
            .help("Time until displacement stays within ±1% of target with minimal velocity.")
            Divider().overlay(theme.rule)
            MetricCell(
                label: "PEAK OVERSHOOT",
                compactLabel: "OVERSHOOT",
                value: String(format: "+%.2f %%", metrics.peakOvershootPercent),
                valueColor: metrics.peakOvershootPercent > 0.25 ? theme.accent : theme.ink,
                theme: theme
            )
            .help("Maximum distance the spring travels past its target before rebounding.")
            Divider().overlay(theme.rule)
            MetricCell(
                label: "PEAK VELOCITY",
                compactLabel: "PEAK VEL",
                value: String(format: "%.2f u/s", metrics.peakVelocity),
                valueColor: theme.ink,
                theme: theme
            )
            .help("Fastest normalized speed reached during the motion.")
            Divider().overlay(theme.rule)
            MetricCell(
                label: "HALF-LIFE DECAY",
                compactLabel: "HALF-LIFE",
                value: "\(Int(round(metrics.halfLifeDecay * 1000))) ms",
                valueColor: theme.ink,
                theme: theme
            )
            .help("Time for oscillation energy envelope to halve (ln 2 / ζ·ω₀).")
            Divider().overlay(theme.rule)
            MetricCell(
                label: "HAPTIC DETENTS",
                compactLabel: "DETENTS",
                value: "\(metrics.zeroCrossingTimes.count) detent\(metrics.zeroCrossingTimes.count == 1 ? "" : "s")",
                valueColor: theme.ink,
                theme: theme
            )
            .help("Number of perceptible target crossings that trigger haptic/audio ticks.")
        }
        .frame(height: 54)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct MetricCell: View {
    let label: String
    let compactLabel: String
    let value: String
    let valueColor: Color
    let theme: HorologyTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                Text(label)
                    .font(.system(size: 9.0, weight: .semibold, design: .monospaced))
                    .tracking(0.5)
                    .foregroundColor(theme.inkTertiary)
                    .lineLimit(1)
                    .fixedSize()
                Text(compactLabel)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(0.4)
                    .foregroundColor(theme.inkTertiary)
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(value)
                .font(HorologyTypography.metricValue.monospacedDigit())
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
