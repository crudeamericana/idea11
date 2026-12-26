import SwiftUI

struct TelemetryStripView: View {
    let metrics: SpringMetrics
    let theme: HorologyTheme

    var body: some View {
        HStack(spacing: 0) {
            MetricCell(
                label: "SETTLING (1%)",
                value: "\(Int(round(metrics.settlingTime * 1000))) ms",
                valueColor: theme.ink,
                theme: theme
            )
            Divider().overlay(theme.rule)
            MetricCell(
                label: "PEAK OVERSHOOT",
                value: String(format: "+%.2f %%", metrics.peakOvershootPercent),
                valueColor: metrics.peakOvershootPercent > 0.25 ? theme.accent : theme.ink,
                theme: theme
            )
            Divider().overlay(theme.rule)
            MetricCell(
                label: "PEAK VELOCITY",
                value: String(format: "%.2f u/s", metrics.peakVelocity),
                valueColor: theme.ink,
                theme: theme
            )
            Divider().overlay(theme.rule)
            MetricCell(
                label: "HALF-LIFE DECAY",
                value: "\(Int(round(metrics.halfLifeDecay * 1000))) ms",
                valueColor: theme.ink,
                theme: theme
            )
            Divider().overlay(theme.rule)
            MetricCell(
                label: "HAPTIC DETENTS",
                value: "\(metrics.zeroCrossingTimes.count) crossing\(metrics.zeroCrossingTimes.count == 1 ? "" : "s")",
                valueColor: theme.ink,
                theme: theme
            )
        }
        .frame(height: 54)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.rule, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct MetricCell: View {
    let label: String
    let value: String
    let valueColor: Color
    let theme: HorologyTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.0, weight: .semibold, design: .monospaced))
                .tracking(0.5)
                .foregroundColor(theme.inkTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value)
                .font(HorologyTypography.metricValue.monospacedDigit())
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
