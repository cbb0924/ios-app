import CoreGraphics

/// 把数值夹在闭区间内（对应 Swift 标准库的 `clamped` 语义）
func clamp<T: Comparable>(_ value: T, lower: T, upper: T) -> T {
    min(max(value, lower), upper)
}
