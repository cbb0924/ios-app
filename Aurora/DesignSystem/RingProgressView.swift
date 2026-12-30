import SwiftUI

/// 自研环形进度条：渐变描边 + 圆角端点，进度变化时带平滑动画。
struct RingProgressView: View {
    let progress: Double
    var lineWidth: CGFloat = 12
    var colors: [Color]
    var track: Color

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: max(0.001, clamped))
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
                .animation(.easeInOut(duration: 0.45), value: clamped)
        }
        .padding(lineWidth / 2)
    }
}

/// 自研水平进度条
struct ProgressBar: View {
    let value: Double
    var height: CGFloat = 8
    var colors: [Color]
    var track: Color

    private var clamped: CGFloat {
        CGFloat(min(max(value, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, proxy.size.width * clamped))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.4), value: clamped)
    }
}
