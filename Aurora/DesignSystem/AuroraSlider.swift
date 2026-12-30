import SwiftUI

/// 自研滑动条：主题渐变已填充轨道 + 可按步长吸附的圆形滑块。
struct AuroraSlider: View {
    @Environment(\.auroraTheme) private var theme
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1

    @State private var isDragging = false

    private var fraction: CGFloat {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(max((value - range.lowerBound) / span, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let knobSize: CGFloat = isDragging ? 26 : 22
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.track)
                    .frame(height: 8)
                Capsule()
                    .fill(LinearGradient(colors: [theme.accent, theme.accentSecondary], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, width * fraction), height: 8)
                Circle()
                    .fill(theme.cardFill)
                    .frame(width: knobSize, height: knobSize)
                    .overlay(Circle().strokeBorder(theme.accent, lineWidth: 3))
                    .shadow(color: theme.shadowColor, radius: 6, x: 0, y: 2)
                    .offset(x: max(0, min(width - knobSize, width * fraction - knobSize / 2)))
                    .animation(.spring(response: 0.2, dampingFraction: 0.8), value: isDragging)
            }
            .frame(height: 34)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        updateValue(locationX: gesture.location.x, width: width)
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
        }
        .frame(height: 34)
    }

    private func updateValue(locationX: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let ratio = Double(min(max(locationX / width, 0), 1))
        let raw = range.lowerBound + ratio * (range.upperBound - range.lowerBound)
        let snapped = step > 0 ? (raw / step).rounded() * step : raw
        let clamped = min(max(snapped, range.lowerBound), range.upperBound)
        if abs(clamped - value) > 0.0001 {
            value = clamped
            Haptics.selection()
        }
    }
}
