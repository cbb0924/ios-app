import UIKit

/// 统一的触感反馈入口。
/// 是否真正触发由 `SettingsStore.hapticsEnabled` 同步到 `isEnabled`。
@MainActor
enum Haptics {
    /// 全局开关
    static var isEnabled = true

    /// 轻/中/重冲击反馈
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    /// 选择变化反馈
    static func selection() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// 成功 / 警告 / 错误通知反馈
    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
