import SwiftUI

// 小组件扩展专用的小型绘图组件。
// 扩展 target 不引用主工程的 DesignSystem，这里提供轻量版的环形进度、折线图与柱状图。

/// 小组件环形进度
struct WidgetRing: View {
    let progress: Double
    let colors: [Color]
    let track: Color
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(
                    AngularGradient(
                        colors: colors + [colors[0]],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
    }
}

/// 小组件水平进度条
struct WidgetBar: View {
    let value: Double
    let colors: [Color]
    let track: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, proxy.size.width * CGFloat(min(max(value, 0), 1))))
            }
        }
        .frame(height: height)
    }
}

/// 小组件迷你折线图
struct WidgetSparkline: View {
    let values: [Double]
    let colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            let points = normalizedPoints(in: proxy.size)
            ZStack {
                if points.count > 1 {
                    Path { path in
                        if let first = points.first, let last = points.last {
                            path.move(to: CGPoint(x: first.x, y: proxy.size.height))
                            path.addLine(to: first)
                            for point in points.dropFirst() {
                                path.addLine(to: point)
                            }
                            path.addLine(to: CGPoint(x: last.x, y: proxy.size.height))
                            path.closeSubpath()
                        }
                    }
                    .fill(
                        LinearGradient(
                            colors: [colors[0].opacity(0.3), colors[0].opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Path { path in
                        guard let first = points.first else { return }
                        path.move(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                    }
                    .stroke(
                        LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard values.count > 1, let minValue = values.min(), let maxValue = values.max() else {
            return []
        }
        let span = max(maxValue - minValue, 0.0001)
        let topPadding = size.height * 0.14
        let drawableHeight = size.height * 0.72
        return values.enumerated().map { index, value in
            let x = CGFloat(index) / CGFloat(values.count - 1) * size.width
            let ratio = CGFloat((value - minValue) / span)
            let y = topPadding + drawableHeight * (1 - ratio)
            return CGPoint(x: x, y: y)
        }
    }
}

/// 小组件迷你柱状图
struct WidgetColumns: View {
    let values: [Double]
    let labels: [String]
    let highlight: Color
    let normal: Color
    let labelColor: Color
    var highlightLast: Bool = true

    private var maxValue: Double {
        max(values.max() ?? 1, 1)
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(values.indices, id: \.self) { index in
                    column(index: index)
                }
            }
            .frame(height: 52, alignment: .bottom)
            HStack(spacing: 6) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(labelColor)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func column(index: Int) -> some View {
        let isHighlight = highlightLast && index == values.count - 1
        let ratio = CGFloat(values[index] / maxValue)
        return Capsule()
            .fill(isHighlight ? highlight : normal)
            .frame(height: max(6, ratio * 52))
            .frame(maxWidth: .infinity)
    }
}
