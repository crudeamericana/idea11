import SwiftUI

struct SpringSparkline: View {
    let params: SpringParameters
    let color: Color
    var lineWidth: CGFloat = 1.6

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let horizon = max(0.85, SpringSolver.recommendedHorizon(for: params) * 0.9)
            let steps = 40
            var path = Path()
            for i in 0...steps {
                let t = horizon * Double(i) / Double(steps)
                let val = SpringSolver.state(at: t, from: 0, velocity: params.initialVelocity, target: 1.0, params: params).position
                let x = CGFloat(i) / CGFloat(steps) * (w - 4) + 2
                // Map [-0.15, 1.38] onto vertical bounds
                let norm = (val + 0.12) / 1.50
                let y = h - 2 - CGFloat(max(0, min(1, norm))) * (h - 4)
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
