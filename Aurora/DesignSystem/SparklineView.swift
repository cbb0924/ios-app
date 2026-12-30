import SwiftUI

/// 自研迷你折线图：渐变描边 + 底部渐变填充，用于心率、资产走势等实时曲线。
struct SparklineView: View {
    let values: [Double]
    var colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            let points = normalizedPoints(in: proxy.size)
            ZStack {
                if points.count > 1 {
                    areaPath(points: points, size: proxy.size)
                        .fill(
                            LinearGradient(
                                colors: [colors[0].opacity(0.32), colors[0].opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    linePath(points: points)
                        .stroke(
                            LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                        )
                    if let last = points.last {
                        Circle()
                            .fill(colors[0])
                            .frame(width: 8, height: 8)
                            .position(last)
                    }
                }
            }
        }
    }

    /// 把原始数值映射为视图坐标点
    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard values.count > 1, let minValue = values.min(), let maxValue = values.max() else {
            return []
        }
        let span = max(maxValue - minValue, 0.0001)
        let topPadding = size.height * 0.12
        let drawableHeight = size.height * 0.76
        return values.enumerated().map { index, value in
            let x = CGFloat(index) / CGFloat(values.count - 1) * size.width
            let ratio = CGFloat((value - minValue) / span)
            let y = topPadding + drawableHeight * (1 - ratio)
            return CGPoint(x: x, y: y)
        }
    }

    private func linePath(points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
        }
    }

    private func areaPath(points: [CGPoint], size: CGSize) -> Path {
        Path { path in
            guard let first = points.first, let last = points.last else { return }
            path.move(to: CGPoint(x: first.x, y: size.height))
            path.addLine(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: last.x, y: size.height))
            path.closeSubpath()
        }
    }
}
