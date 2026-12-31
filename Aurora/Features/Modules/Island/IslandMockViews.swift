import SwiftUI

/// 灵动岛模拟胶囊：App 内预览与编辑器预览使用的大致轮廓（非系统真实灵动岛）。
struct IslandMockPill: View {
    let spec: IslandComponent
    let date: Date
    /// 系统实时读数（仅网速 / 内存组件使用）
    var metrics: IslandSystemMetrics = IslandSystemMetrics()

    var body: some View {
        HStack(spacing: 8) {
            IslandCompactLeading(spec: spec)
            Spacer(minLength: 0)
            IslandCompactTrailing(spec: spec, date: date, metrics: metrics)
        }
        .padding(.horizontal, 13)
        .frame(width: 166, height: 42)
        .background(Color.black, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 5)
    }
}

/// 灵动岛模拟展开态：与真实灵动岛展开布局保持一致的排版。
struct IslandMockExpanded: View {
    let spec: IslandComponent
    let date: Date
    /// 系统实时读数（仅网速 / 内存组件使用）
    var metrics: IslandSystemMetrics = IslandSystemMetrics()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                IslandExpandedLeading(spec: spec, date: date, metrics: metrics)
                Spacer(minLength: 6)
                IslandExpandedTrailing(spec: spec, date: date, metrics: metrics)
            }
            IslandExpandedBottom(spec: spec, date: date, metrics: metrics)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.26), radius: 14, x: 0, y: 8)
    }
}
