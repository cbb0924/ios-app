import Combine
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

// MARK: - 浏览器控制器

/// 内置移动浏览器控制器。
///
/// 持有 `WKWebView` 实例并把加载进度、后退可用性、页面标题与错误信息
/// 通过 `@Published` 发布给 SwiftUI；同时处理 `target="_blank"`、非 http(s) 链接、
/// 加载失败、网页内的文件上传（`<input type="file">`）与文件下载，
/// 并监听网页滚动视图的偏移实现顶部下拉刷新状态。
@MainActor
final class LinkBrowserController: NSObject, ObservableObject {

    /// 实际加载网页的 WebView（由 `LinkWebContainer` 放到界面上）
    let webView: WKWebView

    @Published private(set) var isLoading = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var canGoBack = false
    @Published private(set) var pageTitle: String = ""
    @Published private(set) var currentHost: String = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var failedURLString: String?
    /// 顶部下拉刷新进度（0...1，1 表示已达到触发阈值）
    @Published private(set) var pullProgress: CGFloat = 0
    /// 是否正在执行下拉刷新（指示器显示转圈，直到本次加载结束）
    @Published private(set) var isRefreshing = false

    /// 下载或文件选择失败时的提示文案（界面弹 Toast 后调用 `clearDownloadFailure()` 清空）
    @Published private(set) var downloadFailure: String?

    /// 触发下拉刷新所需的拉动距离
    private let refreshThreshold: CGFloat = 70
    /// 本次下拉刷新开始时间（用于保证指示器最短展示时间）
    private var refreshStartedAt: Date?
    /// 本次下拉刷新是否真的启动过加载
    private var refreshSawLoading = false
    /// 下拉过程中是否已经越过阈值（用来只触发一次轻触觉）
    private var didPullCrossThreshold = false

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
        // 关闭 WebKit 自带的整页边缘前进 / 后退手势，改由页面边缘的自定义手势接管（带边缘把柄指示）
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = true
        webView.isOpaque = false
        webView.backgroundColor = .white
        self.webView = webView

        super.init()
        // 必须在 super.init 之后才能把 self 设为代理
        webView.navigationDelegate = self
        webView.uiDelegate = self
        bindState(of: webView)
        bindPullToRefresh()
        load(address)
    }

    // MARK: - 状态绑定

    /// 通过 KVO 把 WebView 的状态同步到 `@Published` 属性（均在主线程触发）
    private func bindState(of webView: WKWebView) {
        webView.publisher(for: \.isLoading)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                guard let self else { return }
                self.isLoading = value
                if value {
                    if self.isRefreshing { self.refreshSawLoading = true }
                } else {
                    self.finishRefreshingIfNeeded()
                }
            }
            .store(in: &cancellables)

        webView.publisher(for: \.estimatedProgress)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.progress = value }
            .store(in: &cancellables)

        webView.publisher(for: \.canGoBack)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.canGoBack = value }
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

    /// 后退上一级
    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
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

    // MARK: - 顶部下拉刷新

    /// 监听网页滚动视图的拖动与偏移：只有网页已经在最顶部、继续往下拉出现回弹时才计入刷新进度，
    /// 所以正常滚动网页不会误触发，也不会影响网页内部的滑动操作。
    private func bindPullToRefresh() {
        let scrollView = webView.scrollView
        // 内容不足一屏的网页也允许在顶部下拉触发刷新
        scrollView.alwaysBounceVertical = true
        // 监听拖动结束（松手 / 取消）来结算刷新，比 KVO isDragging 更可靠
        scrollView.panGestureRecognizer.addTarget(self, action: #selector(handlePanGesture(_:)))

        // contentOffset 的 KVO 在主线程同步回调，这里不再切线程，保证进度与手指同帧
        scrollView.publisher(for: \.contentOffset)
            .sink { [weak self] _ in self?.updatePullProgress() }
            .store(in: &cancellables)
    }

    /// 网页滚动视图的拖动手势状态变化：手指松开（或手势被取消）时结算下拉刷新
    @objc private func handlePanGesture(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .ended, .cancelled, .failed:
            endPull()
        default:
            break
        }
    }

    /// 手指按住拖动时，按顶部回弹距离更新下拉进度（松手回弹 / 惯性滑动期间不更新）
    private func updatePullProgress() {
        let scrollView = webView.scrollView
        guard !isRefreshing, scrollView.isDragging else { return }
        // 静止时 contentOffset.y == -adjustedContentInset.top，超出部分即顶部回弹距离
        let overscroll = -(scrollView.contentOffset.y + scrollView.adjustedContentInset.top)
        let next = min(max(overscroll, 0) / refreshThreshold, 1)
        guard abs(next - pullProgress) > 0.001 else { return }
        pullProgress = next

        if next >= 1, !didPullCrossThreshold {
            didPullCrossThreshold = true
            Haptics.impact(.light)
        } else if next < 1, didPullCrossThreshold {
            didPullCrossThreshold = false
        }
    }

    /// 松手：达到阈值就开始刷新，否则把下拉进度弹回 0
    private func endPull() {
        guard !isRefreshing else { return }
        didPullCrossThreshold = false
        if pullProgress >= 1 {
            beginRefreshing()
        } else if pullProgress > 0 {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                pullProgress = 0
            }
        }
    }

    /// 松手触发刷新：保留顶部指示器并重新加载当前网页
    private func beginRefreshing() {
        Haptics.impact(.medium)
        isRefreshing = true
        refreshSawLoading = false
        refreshStartedAt = Date()
        pullProgress = 0
        reload()
        // 兜底：若 reload 没能启动加载（例如地址异常），0.8 秒后自动收起指示器
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self, self.isRefreshing, !self.refreshSawLoading, !self.webView.isLoading else { return }
            withAnimation(.easeOut(duration: 0.22)) { self.isRefreshing = false }
        }
    }

    /// 本次刷新加载结束后收起指示器（保留最短展示时间，避免一闪而过）
    private func finishRefreshingIfNeeded() {
        guard isRefreshing else { return }
        let elapsed = Date().timeIntervalSince(refreshStartedAt ?? Date())
        let remaining = max(0, 0.5 - elapsed)
        Task { @MainActor [weak self] in
            if remaining > 0 {
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            }
            guard let self, self.isRefreshing, !self.webView.isLoading else { return }
            self.refreshSawLoading = false
            withAnimation(.easeOut(duration: 0.22)) {
                self.isRefreshing = false
            }
        }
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
/// 进入本页后模块底部页签栏会自动隐藏，网页区域一直延伸到屏幕底部；
/// 页面顶部为加载进度条，导航栏只保留返回按钮与动态页面标题，不再有前进 / 后退 / 刷新按钮：
/// - 左右两侧边缘向中间滑（松手越过阈值）都是「返回上一级」（网页后退），已去掉前进；
/// - 在网页最顶部继续往下拉（松手越过阈值）刷新当前网页，顶部显示磨砂玻璃刷新胶囊；
/// 两种手势都只在屏幕边缘窄条 / 网页顶部回弹时识别，不影响网页自身滚动与点击；
/// 页面同时关闭系统整页侧滑返回，避免有页眉时右滑直接退出网页回到模块首页；
/// 每个站点可在配置里关闭「显示页眉」——关闭后隐藏整个导航栏，网页真正全屏显示
/// （返回仍可用边缘手势或侧边栏「返回上一级 / 返回首页」）；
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
    /// 是否显示顶部页眉（导航栏）；由站点配置决定
    private let showsHeader: Bool

    init(payload: DetailPayload) {
        _controller = StateObject(wrappedValue: LinkBrowserController(address: payload.referenceID))
        self.fallbackTitle = payload.title
        self.showsHeader = payload.showsHeader
    }

    private var navTitle: String {
        controller.pageTitle.isEmpty ? fallbackTitle : controller.pageTitle
    }

    var body: some View {
        LinkWebContainer(controller: controller)
            .background(Color.white)
            // 关闭系统整页侧滑返回：页面自己的左右边缘手势才是「返回上一级」
            .background(LinkPopGestureBlocker())
            .coordinateSpace(name: LinkBrowserGestureOverlay.coordinateSpaceName)
            .overlay {
                LinkBrowserGestureOverlay(
                    canGoBack: controller.canGoBack,
                    onBack: { controller.goBack() }
                )
            }
            .overlay {
                if let message = controller.errorMessage {
                    errorOverlay(message)
                }
            }
            .overlay(alignment: .top) {
                LinkRefreshIndicator(
                    progress: controller.pullProgress,
                    isRefreshing: controller.isRefreshing
                )
                .padding(.top, 10)
            }
            .overlay(alignment: .top) {
                if controller.isLoading {
                    progressBar
                }
            }
            .background(Color.white.ignoresSafeArea())
            // 去掉底部工具栏后让网页一直铺到屏幕底边，由 WebView 自身的滚动安全区保证内容不被 Home 指示条盖住
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(navTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar(showsHeader ? .visible : .hidden, for: .navigationBar)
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
