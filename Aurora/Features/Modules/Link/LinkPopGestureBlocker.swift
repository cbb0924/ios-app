import SwiftUI
import UIKit

/// 关闭当前导航栈的系统整页侧滑返回手势。
///
/// 外链浏览器页面有自己的左右边缘「返回上一级」手势（网页历史后退）；
/// 系统自带的侧滑返回会把整个网页页面弹回模块首页（有页眉时尤其明显），
/// 所以进入页面时禁用系统手势，页面离开时恢复原状态。
struct LinkPopGestureBlocker: UIViewControllerRepresentable {

    func makeUIViewController(context: Context) -> BlockerViewController {
        BlockerViewController()
    }

    func updateUIViewController(_ uiViewController: BlockerViewController, context: Context) {
        uiViewController.apply()
    }

    /// 挂在页面上但不显示内容，只负责找到所在导航控制器并开关侧滑返回
    final class BlockerViewController: UIViewController {
        /// 被本控制器关闭前的原始状态，用于页面离开时恢复
        private var originalEnabled: Bool?

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            apply()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            restore()
        }

        /// 禁用侧滑返回（只在当前确实位于导航栈内时生效）
        func apply() {
            guard let gesture = navigationController?.interactivePopGestureRecognizer else { return }
            if originalEnabled == nil {
                originalEnabled = gesture.isEnabled
            }
            if gesture.isEnabled {
                gesture.isEnabled = false
            }
        }

        /// 恢复进入页面前的侧滑返回状态
        private func restore() {
            guard let originalEnabled else { return }
            navigationController?.interactivePopGestureRecognizer?.isEnabled = originalEnabled
            self.originalEnabled = nil
        }
    }
}
