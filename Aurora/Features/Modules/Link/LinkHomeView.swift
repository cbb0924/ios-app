import SwiftUI
import UIKit

/// 外链模块 · 首页页签。
///
/// 把「配置」页签里维护的站点以双列卡片网格展示：置顶站点排在最前，
/// 点击卡片即记录打开时间并进入内置移动浏览器（或在设置里改用系统 Safari）。
/// 长按卡片可以快速置顶 / 取消置顶、复制网址、用系统 Safari 打开或删除。
struct LinkHomeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: LinkRuntime

    /// 待删除的站点（长按卡片的删除操作先弹出确认框）
    @State private var pendingDelete: ExternalLink?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        let links = runtime.orderedLinks
        ModulePage(
            eyebrow: "LINKS · 首页",
            title: "外链",
            subtitle: subtitleText(count: links.count)
        ) {
            if links.isEmpty {
                emptyCard
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(links) { link in
                        linkCard(link)
                    }
                }
            }
        }
        .confirmationDialog(
            "删除这个外链？",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { link in
            Button("删除「\(link.title)」", role: .destructive) {
                runtime.deleteLink(link)
                pendingDelete = nil
                env.toast.show("已删除「\(link.title)」", symbol: "trash.fill")
            }
            Button("取消", role: .cancel) {
                pendingDelete = nil
            }
        } message: { _ in
            Text("删除后首页不再显示这个站点，需要时可以在「配置」页重新添加。")
        }
    }

    // MARK: - 副标题

    private func subtitleText(count: Int) -> String {
        if count == 0 {
            return "把常用网站配置进来，点开卡片就能直接浏览网页"
        }
        return "共 \(count) 个站点 · 置顶 \(runtime.pinnedCount) 个 · 点击卡片直接打开"
    }

    // MARK: - 站点卡片

    private func linkCard(_ link: ExternalLink) -> some View {
        Button {
            open(link)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 4) {
                    iconTile(link, size: 44, cornerRadius: 13, fontSize: 18)
                    Spacer(minLength: 2)
                    if link.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.accent)
                            .frame(width: 24, height: 24)
                            .background(theme.accent.opacity(0.12), in: Circle())
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(link.title)
                        .font(theme.font(.headline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                    if runtime.showAddressOnCard {
                        Text(link.hostText)
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textTertiary)
                            .lineLimit(1)
                    }
                    if !link.note.isEmpty {
                        Text(link.note)
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cardFill, in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 2, 14), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: max(theme.cornerRadius - 2, 14), style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
            .shadow(color: theme.shadowColor, radius: theme.shadowRadius * 0.7, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                runtime.togglePin(link)
            } label: {
                Label(link.isPinned ? "取消置顶" : "置顶", systemImage: link.isPinned ? "pin.slash" : "pin")
            }
            Button {
                copyAddress(link)
            } label: {
                Label("复制网址", systemImage: "doc.on.doc")
            }
            Button {
                openInSystemBrowser(link)
            } label: {
                Label("在 Safari 打开", systemImage: "safari")
            }
            Divider()
            Button(role: .destructive) {
                pendingDelete = link
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    /// 站点图标：渐变圆角方块 + 白色 SF Symbol
    private func iconTile(_ link: ExternalLink, size: CGFloat, cornerRadius: CGFloat, fontSize: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: link.tintHex), Color(hex: link.secondaryHex)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
            Image(systemName: link.symbol)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    // MARK: - 空状态

    private var emptyCard: some View {
        AuroraCard(padding: 22) {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(theme.accent.opacity(0.12))
                        .frame(width: 72, height: 72)
                    Image(systemName: "link")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(theme.accent)
                }
                Text("还没有配置外链")
                    .font(theme.font(.headline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text("在「配置」页签里添加常用网站（例如知乎、B 站、GitHub），首页会以卡片形式展示，点击即可在内置浏览器里打开。")
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .linkConfig
                    }
                } label: {
                    Label("去配置", systemImage: "plus.circle.fill")
                }
                .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 操作

    /// 打开站点：记录打开时间，然后按偏好进入内置浏览器或系统 Safari
    private func open(_ link: ExternalLink) {
        guard let url = link.url else {
            env.toast.show("网址无效：\(link.address)", symbol: "exclamationmark.triangle.fill")
            return
        }
        Haptics.selection()
        runtime.recordOpen(link)
        if runtime.openInSystemBrowser {
            UIApplication.shared.open(url)
        } else {
            router.push(.linkWeb(link))
        }
    }

    private func openInSystemBrowser(_ link: ExternalLink) {
        guard let url = link.url else { return }
        runtime.recordOpen(link)
        UIApplication.shared.open(url)
    }

    private func copyAddress(_ link: ExternalLink) {
        UIPasteboard.general.string = link.address
        Haptics.selection()
        env.toast.show("已复制网址", symbol: "doc.on.doc.fill")
    }
}
