import SwiftUI

struct CircularVisualizerView: View {
    let levels: [Float]
    let bassLevel: Float
    let style: VisualizerStyle
    let color: Color
    let innerRadius: CGFloat
    let maxBarLength: CGFloat
    var sensitivity: Double = 1.0
    var thickness: Double = 1.0
    var glow: Double = 0.35
    var isOverlay: Bool = false

    var body: some View {
        if style != .off {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let count = max(16, levels.count)
                let sens = max(0.4, min(2.5, sensitivity))
                let thick = CGFloat(max(0.5, min(2.2, thickness)))
                let glowAmt = max(0.0, min(1.0, glow))
                let radius = innerRadius + CGFloat(min(1.5, Double(bassLevel) * sens)) * (isOverlay ? 2.5 : 5.0)
                let twoPi = Double.pi * 2.0

                if glowAmt > 0.05 {
                    context.addFilter(.shadow(color: color.opacity(0.45 + 0.45 * glowAmt), radius: CGFloat(4.0 + glowAmt * 14.0)))
                }

                switch style {
                case .off:
                    break

                case .radialBars:
                    let barWidth = max(1.6, min(7.0, (twoPi * Double(radius)) / Double(count) * 0.44 * Double(thick)))
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.05, min(1.0, Double(levels[i % levels.count]) * sens)))
                        let len = max(3.5, mag * maxBarLength)
                        let p1 = point(center: center, radius: radius, angle: angle)
                        let p2 = point(center: center, radius: radius + len, angle: angle)
                        var path = Path()
                        path.move(to: p1)
                        path.addLine(to: p2)
                        context.stroke(
                            path,
                            with: .color(color.opacity(0.45 + 0.55 * Double(mag))),
                            style: StrokeStyle(lineWidth: barWidth, lineCap: .round)
                        )
                    }

                case .mirroredBars:
                    let barWidth = max(1.5, min(6.5, (twoPi * Double(radius)) / Double(count) * 0.42 * Double(thick)))
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.05, min(1.0, Double(levels[i % levels.count]) * sens)))
                        let outLen = max(3, mag * maxBarLength * 0.88)
                        let inLen = max(2, mag * maxBarLength * 0.30)
                        let p1 = point(center: center, radius: max(4, radius - inLen), angle: angle)
                        let p2 = point(center: center, radius: radius + outLen, angle: angle)
                        var path = Path()
                        path.move(to: p1)
                        path.addLine(to: p2)
                        context.stroke(
                            path,
                            with: .color(color.opacity(0.5 + 0.5 * Double(mag))),
                            style: StrokeStyle(lineWidth: barWidth, lineCap: .round)
                        )
                    }

                case .continuousWave:
                    var pts: [CGPoint] = []
                    pts.reserveCapacity(count)
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.04, min(1.0, Double(levels[i % levels.count]) * sens)))
                        let r = radius + mag * maxBarLength * 0.92
                        pts.append(point(center: center, radius: r, angle: angle))
                    }
                    let closed = smoothClosedPath(points: pts)
                    if !isOverlay {
                        context.fill(closed, with: .color(color.opacity(0.14 + 0.14 * glowAmt)))
                    }
                    context.stroke(
                        closed,
                        with: .color(color.opacity(0.92)),
                        style: StrokeStyle(lineWidth: 2.6 * thick, lineCap: .round, lineJoin: .round)
                    )
                    var outerPts: [CGPoint] = []
                    outerPts.reserveCapacity(count)
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.04, min(1.0, Double(levels[(i + 2) % levels.count]) * sens)))
                        let r = radius + 6 + mag * maxBarLength * 1.05
                        outerPts.append(point(center: center, radius: r, angle: angle))
                    }
                    context.stroke(
                        smoothClosedPath(points: outerPts),
                        with: .color(color.opacity(0.32)),
                        style: StrokeStyle(lineWidth: 1.3 * thick, lineCap: .round, lineJoin: .round)
                    )

                case .dualRing:
                    var ringPath = Path()
                    ringPath.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                    context.stroke(ringPath, with: .color(color.opacity(0.78)), lineWidth: 2.1 * thick)

                    let barWidth = max(1.4, min(5.5, (twoPi * Double(radius + 6)) / Double(count) * 0.36 * Double(thick)))
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.05, min(1.0, Double(levels[i % levels.count]) * sens)))
                        let len = max(3, mag * maxBarLength * 0.85)
                        let p1 = point(center: center, radius: radius + 6, angle: angle)
                        let p2 = point(center: center, radius: radius + 6 + len, angle: angle)
                        var path = Path()
                        path.move(to: p1)
                        path.addLine(to: p2)
                        context.stroke(
                            path,
                            with: .color(color.opacity(0.45 + 0.55 * Double(mag))),
                            style: StrokeStyle(lineWidth: barWidth, lineCap: .round)
                        )
                    }

                case .dottedOrbit:
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * twoPi - Double.pi / 2
                        let mag = CGFloat(max(0.05, min(1.0, Double(levels[i % levels.count]) * sens)))
                        let r = radius + 6 + mag * maxBarLength * 0.92
                        let dotCenter = point(center: center, radius: r, angle: angle)
                        let dotSize = (2.8 + mag * 4.2) * (0.7 + 0.45 * thick)
                        let rect = CGRect(
                            x: dotCenter.x - dotSize / 2,
                            y: dotCenter.y - dotSize / 2,
                            width: dotSize,
                            height: dotSize
                        )
                        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.42 + 0.58 * Double(mag))))
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func point(center: CGPoint, radius: CGFloat, angle: Double) -> CGPoint {
        CGPoint(
            x: center.x + CGFloat(cos(angle)) * radius,
            y: center.y + CGFloat(sin(angle)) * radius
        )
    }

    private func smoothClosedPath(points: [CGPoint]) -> Path {
        var path = Path()
        guard points.count >= 3 else { return path }
        let firstMid = midpoint(points[points.count - 1], points[0])
        path.move(to: firstMid)
        for i in 0..<points.count {
            let p = points[i]
            let next = points[(i + 1) % points.count]
            path.addQuadCurve(to: midpoint(p, next), control: p)
        }
        path.closeSubpath()
        return path
    }

    private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }
}
