import Combine
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

// MARK: - 浏览器控制器

/// 内置移动浏览器控制器。
///
/// 持有 `WKWebView` 实例并把加载进度、前进 / 后退可用性、页面标题与错误信息
/// 通过 `@Published` 发布给 SwiftUI；同时处理 `target="_blank"`、非 http(s) 链接、
/// 加载失败、网页内的文件上传（`<input type="file">`）与文件下载。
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

    /// 下载或文件选择失败时的提示文案（界面弹 Toast 后调用 `clearDownloadFailure()` 清空）
    @Published private(set) var downloadFailure: String?

    private let initialAddress: String
    private var cancellables = Set<AnyCancellable>()

    /// 等待网页 `<input type="file">` 回调的文件选择结果
    private var uploadCompletion: (([URL]?) -> Void)?
    /// 进行中的下载任务（`WKDownload.delegate` 是弱引用，必须自己持有）
    private var activeDownloads: [ObjectIdentifier: WKDownload] = [:]
    /// 各下载任务的保存位置
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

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

    /// 清空下载失败提示
    func clearDownloadFailure() {
        downloadFailure = nil
    }

    // MARK: - 错误处理

    private func handle(_ error: Error) {
        let nsError = error as NSError
        // 被新的跳转取消不是真正的错误
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        // 导航转成下载时 WebKit 会用 102（Frame load interrupted）打断原导航，不算页面加载失败
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return }
        errorMessage = error.localizedDescription
        let failing = nsError.userInfo[NSURLErrorFailingURLStringErrorKey] as? String
        failedURLString = failing ?? webView.url?.absoluteString ?? initialAddress
    }

    // MARK: - 文件下载

    /// 开始跟踪一个下载任务（回调到达前必须保持强引用）
    private func startTracking(_ download: WKDownload) {
        download.delegate = self
        activeDownloads[ObjectIdentifier(download)] = download
    }

    /// 下载结束（成功或失败）后释放对任务的引用
    private func finishTracking(_ download: WKDownload) {
        activeDownloads.removeValue(forKey: ObjectIdentifier(download))
    }

    /// 生成临时下载目录里的保存位置，自动避开重名文件
    private func makeDownloadDestination(suggestedFilename: String) -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LinkBrowserDownloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let trimmed = suggestedFilename.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawName = trimmed.isEmpty ? "download" : trimmed
        let safeName = rawName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
        let base = (safeName as NSString).deletingPathExtension
        let ext = (safeName as NSString).pathExtension

        var candidate = directory.appendingPathComponent(safeName)
        var index = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let unique = ext.isEmpty ? "\(base) (\(index))" : "\(base) (\(index)).\(ext)"
            candidate = directory.appendingPathComponent(unique)
            index += 1
        }
        return candidate
    }

    /// 下载完成后弹出系统分享面板，可「存储到文件」或用其它 App 打开
    private func presentShareSheet(for fileURL: URL) {
        guard let presenter = topViewController() else {
            downloadFailure = "下载完成，但无法打开分享面板"
            return
        }
        let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }
        presenter.present(activity, animated: true)
    }

    // MARK: - 视图控制器辅助

    /// 找到当前最顶层的视图控制器，用于弹出文件选择器与分享面板
    private func topViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        guard var top = windows.first(where: { $0.isKeyWindow })?.rootViewController
            ?? windows.first?.rootViewController
        else {
            return nil
        }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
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

    /// 导航请求阶段：下载链接直接走下载；非 http(s) 链接（电话、邮件、唤起其它 App 等）交给系统处理
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        // 页面通过 `<a download>`、blob 链接或脚本指定下载时直接下载
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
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

    /// 响应阶段：站点声明为附件或 WebView 无法直接展示的类型（zip、安装包等）改为下载
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.isForMainFrame, shouldDownload(navigationResponse) {
            decisionHandler(.download)
        } else {
            decisionHandler(.allow)
        }
    }

    /// 导航请求变成了下载任务
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        errorMessage = nil
        failedURLString = nil
        startTracking(download)
    }

    /// 导航响应变成了下载任务
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        errorMessage = nil
        failedURLString = nil
        startTracking(download)
    }

    /// 判断一个导航响应是否应该作为文件下载处理
    private func shouldDownload(_ response: WKNavigationResponse) -> Bool {
        if let http = response.response as? HTTPURLResponse,
           let disposition = http.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           disposition.contains("attachment") {
            return true
        }
        return !response.canShowMIMEType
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

    /// 网页里的 `<input type="file">`：弹出系统文件选择器，把选中的文件交回网页。
    ///
    /// 该代理方法由 WebKit 在 iOS 18.4 起提供，低版本系统上网页的文件输入框仍然无法唤起选择器。
    @available(iOS 18.4, *)
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        // 上一次选择还没回调时按取消处理，避免旧回调悬挂
        uploadCompletion?(nil)
        uploadCompletion = completionHandler

        guard let presenter = topViewController() else {
            uploadCompletion = nil
            completionHandler(nil)
            return
        }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = parameters.allowsMultipleSelection
        presenter.present(picker, animated: true)
    }
}

// MARK: - UIDocumentPickerDelegate

extension LinkBrowserController: UIDocumentPickerDelegate {

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let completion = uploadCompletion
        uploadCompletion = nil
        completion?(urls)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        let completion = uploadCompletion
        uploadCompletion = nil
        completion?(nil)
    }
}

// MARK: - WKDownloadDelegate

extension LinkBrowserController: WKDownloadDelegate {

    /// 指定下载文件的保存位置（临时目录）
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let destination = makeDownloadDestination(suggestedFilename: suggestedFilename)
        downloadDestinations[ObjectIdentifier(download)] = destination
        completionHandler(destination)
    }

    /// 下载完成：弹出系统分享面板（存储到「文件」/ 用其它 App 打开）
    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        let destination = downloadDestinations.removeValue(forKey: key)
        finishTracking(download)
        guard let destination, FileManager.default.fileExists(atPath: destination.path) else {
            downloadFailure = "下载完成，但没有找到保存的文件"
            return
        }
        presentShareSheet(for: destination)
    }

    /// 下载失败
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let key = ObjectIdentifier(download)
        downloadDestinations.removeValue(forKey: key)
        finishTracking(download)
        downloadFailure = "下载失败：\(error.localizedDescription)"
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
/// 进入本页后模块底部页签栏会自动隐藏，网页区域一直延伸到页面底部工具栏上方；
/// 顶部为加载进度条与动态页面标题，底部工具栏提供后退 / 前进 / 刷新(停止)；
/// 支持网页内文件上传（`<input type="file">`）与文件下载（完成后弹出系统分享面板）；
/// 加载失败时在页面中央展示错误卡片与「重新加载」按钮。
struct LinkBrowserView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @StateObject private var controller: LinkBrowserController
    /// 已安装的「返回上一级」拦截器令牌
    @State private var backToken: UUID?
    private let fallbackTitle: String

    init(payload: DetailPayload) {
        _controller = StateObject(wrappedValue: LinkBrowserController(address: payload.referenceID))
        self.fallbackTitle = payload.title
    }

    private var navTitle: String {
        controller.pageTitle.isEmpty ? fallbackTitle : controller.pageTitle
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LinkWebContainer(controller: controller)
                if let message = controller.errorMessage {
                    errorOverlay(message)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if controller.isLoading {
                    progressBar
                }
            }

            browserToolbar
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 8)
        }
        .background(Color.white.ignoresSafeArea())
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .tint(theme.accent)
        .onAppear { installBackHandler() }
        .onDisappear { removeBackHandler() }
        .onChange(of: controller.downloadFailure) { _, message in
            guard let message else { return }
            env.toast.show(message, symbol: "exclamationmark.triangle.fill")
            controller.clearDownloadFailure()
        }
    }

    // MARK: - 侧边栏「返回上一级」拦截

    /// 侧边栏的「返回上一级」优先回退网页历史；网页没有上一页时才回到首页卡片
    private func installBackHandler() {
        let browser = controller
        backToken = router.installBackHandler { [weak browser] in
            guard let browser, browser.canGoBack else { return false }
            browser.goBack()
            return true
        }
    }

    private func removeBackHandler() {
        guard let backToken else { return }
        router.removeBackHandler(backToken)
        self.backToken = nil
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
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(theme.tabBarFill.opacity(0.97), in: Capsule())
        .overlay(Capsule().strokeBorder(theme.cardBorder, lineWidth: 1))
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius, x: 0, y: 8)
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
            .frame(height: 42)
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
