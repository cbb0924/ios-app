import SwiftUI

extension Color {
    /// 通过十六进制数值创建颜色，例如 `Color(hex: 0x5B5BF6)`。
    /// - Parameters:
    ///   - hex: 0xRRGGBB 形式的颜色值
    ///   - alpha: 不透明度，默认 1
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
