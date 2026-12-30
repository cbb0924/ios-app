import Foundation

/// 顶部轻提示中心。任意页面 / 服务都可以调用 `show` 弹出一条胶囊提示。
@MainActor
final class ToastCenter: ObservableObject {

    /// 一条提示消息
    struct Toast: Identifiable, Equatable {
        let id = UUID()
        let message: String
        let symbol: String
    }

    /// 当前正在显示的提示（nil 表示不显示）
    @Published private(set) var current: Toast?

    private var dismissTask: Task<Void, Never>?

    /// 显示一条提示，默认 2.2 秒后自动消失
    func show(_ message: String, symbol: String = "checkmark.circle.fill") {
        dismissTask?.cancel()
        current = Toast(message: message, symbol: symbol)
        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }

    /// 立即清除当前提示
    func clear() {
        dismissTask?.cancel()
        current = nil
    }
}
