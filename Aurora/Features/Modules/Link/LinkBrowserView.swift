import Combine
import SwiftUI
import UIKit
import WebKit

// MARK: - 浏览器控制器

/// 内置移动浏览器控制器。
///
/// 持有 `WKWebView` 实例并把加载进度、前进 / 后退可用性、页面标题与错误信息
/// 通过 `@Published` 发布给 SwiftUI；同时处理 `target="_blank"`、非 http(s) 链接与加载失败。
@MainActor
final class LinkBrowserController: NSObject, ObservableObject {

    /// 实际加载网页的 WebView（由 `LinkWebContainer` 放到界面上）
    let webView: WKWebView

    @Published private(set) var isLoading = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var pageTitle: String = ""
    @Published private(set) var currentHost: String = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var failedURLString: String?

    private let initialAddress: String
    private var cancellables = Set<AnyCancellable>()

    init(address: String) {
        self.initialAddress = address

        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.isOpaque = false
        webView.backgroundColor = .white
        self.webView = webView

        super.init()
        // 必须在 super.init 之后才能把 self 设为代理
        webView.navigationDelegate = self
        webView.uiDelegate = self
        bindState(of: webView)
        load(address)
    }

    // MARK: - 状态绑定

    /// 通过 KVO 把 WebView 的状态同步到 `@Published` 属性（均在主线程触发）
    private func bindState(of webView: WKWebView) {
        webView.publisher(for: \.isLoading)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.isLoading = value }
            .store(in: &cancellables)

        webView.publisher(for: \.estimatedProgress)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.progress = value }
            .store(in: &cancellables)

        webView.publisher(for: \.canGoBack)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.canGoBack = value }
            .store(in: &cancellables)

        webView.publisher(for: \.canGoForward)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.canGoForward = value }
            .store(in: &cancellables)

        webView.publisher(for: \.title)
            .receive(on: RunLoop.main)
            .map { $0 ?? "" }
            .sink { [weak self] value in self?.pageTitle = value }
            .store(in: &cancellables)

        webView.publisher(for: \.url)
            .receive(on: RunLoop.main)
            .map { $0?.host ?? "" }
            .sink { [weak self] value in self?.currentHost = value }
            .store(in: &cancellables)
    }

    // MARK: - 浏览控制

    /// 加载指定地址（会清理上一次的错误状态）
    func load(_ address: String) {
        guard let url = URL(string: address) else {
            errorMessage = "网址格式不正确"
            failedURLString = address
            return
        }
        errorMessage = nil
        failedURLString = nil
        webView.load(URLRequest(url: url))
    }

    /// 后退
    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    /// 前进
    func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    /// 刷新当前页面；如果上一次加载失败，则重新加载失败的地址
    func reload() {
        if errorMessage != nil {
            errorMessage = nil
            load(failedURLString ?? initialAddress)
            return
        }
        if webView.url == nil {
            load(initialAddress)
        } else {
            webView.reload()
        }
    }

    /// 停止加载
    func stop() {
        webView.stopLoading()
    }

    /// 用系统默认浏览器打开当前页面（尚未加载出地址时打开初始地址）
    func openExternally() {
        guard let url = webView.url ?? URL(string: initialAddress) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - 错误处理

    private func handle(_ error: Error) {
        let nsError = error as NSError
        // 被新的跳转取消不是真正的错误
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        errorMessage = error.localizedDescription
        let failing = nsError.userInfo[NSURLErrorFailingURLStringErrorKey] as? String
        failedURLString = failing ?? webView.url?.absoluteString ?? initialAddress
    }
}

// MARK: - WKNavigationDelegate

extension LinkBrowserController: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        errorMessage = nil
        failedURLString = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    /// 非 http(s) 链接（电话、邮件、唤起其它 App 等）交给系统处理，不在 WebView 里加载
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased(),
              scheme != "http",
              scheme != "https",
              scheme != "about",
              scheme != "blob",
              scheme != "javascript"
        else {
            decisionHandler(.allow)
            return
        }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
        decisionHandler(.cancel)
    }
}

// MARK: - WKUIDelegate

extension LinkBrowserController: WKUIDelegate {

    /// 处理 `target="_blank"`：在当前 WebView 内打开新窗口对应的链接
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}

// MARK: - SwiftUI 包装

/// `WKWebView` 的 SwiftUI 包装：直接复用控制器持有的实例，不做任何额外配置
private struct LinkWebContainer: UIViewRepresentable {
    let controller: LinkBrowserController

    func makeUIView(context: Context) -> WKWebView {
        controller.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

// MARK: - 浏览器页面

/// 外链内置浏览器页面（点击首页外链卡片后由导航栈压入）。
///
/// 顶部为加载进度条与动态页面标题，底部悬浮工具栏提供后退 / 前进 / 刷新(停止) / Safari 打开；
/// 加载失败时在页面中央展示错误卡片与「重新加载」按钮。
struct LinkBrowserView: View {
    @Environment(\.auroraTheme) private var theme
    @StateObject private var controller: LinkBrowserController
    private let fallbackTitle: String

    init(payload: DetailPayload) {
        _controller = StateObject(wrappedValue: LinkBrowserController(address: payload.referenceID))
        self.fallbackTitle = payload.title
    }

    private var navTitle: String {
        controller.pageTitle.isEmpty ? fallbackTitle : controller.pageTitle
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            LinkWebContainer(controller: controller)
            if let message = controller.errorMessage {
                errorOverlay(message)
            }
        }
        .overlay(alignment: .top) {
            if controller.isLoading {
                progressBar
            }
        }
        .overlay(alignment: .bottom) {
            browserToolbar
        }
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .tint(theme.accent)
    }

    // MARK: - 顶部进度条

    private var progressBar: some View {
        GeometryReader { proxy in
            let ratio = CGFloat(max(0.04, min(1, controller.progress)))
            ZStack(alignment: .leading) {
                theme.accent.opacity(0.18)
                theme.accent
                    .frame(width: proxy.size.width * ratio)
            }
        }
        .frame(height: 2.5)
        .animation(.easeOut(duration: 0.2), value: controller.progress)
        .allowsHitTesting(false)
    }

    // MARK: - 底部浏览器工具栏

    private var browserToolbar: some View {
        HStack(spacing: 4) {
            toolbarButton(
                symbol: "chevron.left",
                title: "后退",
                isEnabled: controller.canGoBack,
                action: { controller.goBack() }
            )
            toolbarButton(
                symbol: "chevron.right",
                title: "前进",
                isEnabled: controller.canGoForward,
                action: { controller.goForward() }
            )
            toolbarButton(
                symbol: controller.isLoading ? "xmark" : "arrow.clockwise",
                title: controller.isLoading ? "停止" : "刷新",
                isEnabled: true,
                action: {
                    if controller.isLoading {
                        controller.stop()
                    } else {
                        controller.reload()
                    }
                }
            )
            toolbarButton(
                symbol: "safari",
                title: "Safari",
                isEnabled: true,
                action: { controller.openExternally() }
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(theme.tabBarFill.opacity(0.97), in: Capsule())
        .overlay(Capsule().strokeBorder(theme.cardBorder, lineWidth: 1))
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius, x: 0, y: 8)
        .padding(.horizontal, 22)
        // 悬浮在模块页签栏上方，避免被页签栏遮挡
        .padding(.bottom, 68)
    }

    private func toolbarButton(
        symbol: String,
        title: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard isEnabled else { return }
            Haptics.selection()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(isEnabled ? theme.accent : theme.textTertiary.opacity(0.5))
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }

    // MARK: - 加载失败

    private func errorOverlay(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(theme.textTertiary)
            Text("页面暂时打不开")
                .font(theme.font(.headline, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Text(message)
                .font(theme.font(.caption))
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let host = controller.currentHost.isEmpty ? nil : controller.currentHost {
                Text(host)
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .lineLimit(1)
            }
            Button {
                Haptics.selection()
                controller.reload()
            } label: {
                Label("重新加载", systemImage: "arrow.clockwise")
            }
            .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: false))
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(
            theme.cardFill,
            in: RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius, x: 0, y: 8)
        .padding(.horizontal, 28)
    }
}
