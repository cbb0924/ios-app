import Combine
import SwiftUI

/// 配置页弹层的打开目标：`link == nil` 表示新建，否则为编辑已有站点
struct LinkEditorTarget: Identifiable {
    let id = UUID()
    let link: ExternalLink?
}

/// 外链模块 · 配置页签。
///
/// 维护站点列表：顶部「添加外链」打开新建弹层；每行可以打开编辑弹层，
/// 也可以通过右侧菜单置顶 / 上移 / 下移 / 删除，顺序与置顶状态会同步到首页卡片网格。
struct LinkConfigView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: LinkRuntime

    /// 正在编辑的弹层目标（nil 表示不展示）
    @State private var editorTarget: LinkEditorTarget?
    /// 待删除的站点（弹出确认框）
    @State private var pendingDelete: ExternalLink?

    var body: some View {
        let links = runtime.orderedLinks
        ModulePage(
            eyebrow: "LINKS · 配置",
            title: "配置",
            subtitle: "添加常用网站并设置图标、配色与排序，首页会按这里的顺序展示"
        ) {
            addButton

            if links.isEmpty {
                emptyTip
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "已配置站点",
                        subtitle: "共 \(links.count) 个 · 置顶 \(runtime.pinnedCount) 个 · 点击站点可修改"
                    )
                    VStack(spacing: 10) {
                        ForEach(links) { link in
                            configRow(link)
                        }
                    }
                }
                Text("提示：置顶的站点会排在首页最前；长按首页卡片也可以快速置顶、复制网址或删除。")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(item: $editorTarget) { target in
            LinkEditorSheet(runtime: runtime, editing: target.link)
                .environmentObject(env)
                .environment(\.auroraTheme, theme)
        }
        .onReceive(NotificationCenter.default.publisher(for: .linkQuickAdd)) { _ in
            // 侧边栏「添加外链」快捷入口
            editorTarget = LinkEditorTarget(link: nil)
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
            Text("删除后首页不再显示这个站点，操作不可撤销。")
        }
    }

    // MARK: - 添加按钮

    private var addButton: some View {
        Button {
            Haptics.selection()
            editorTarget = LinkEditorTarget(link: nil)
        } label: {
            Label("添加外链", systemImage: "plus.circle.fill")
        }
        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
    }

    // MARK: - 空状态提示

    private var emptyTip: some View {
        AuroraCard(padding: 18) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(theme.accent.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("还没有站点")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("点「添加外链」填写网址即可，例如 zhihu.com；保存后首页会出现一张卡片，点击卡片在内置浏览器里打开。")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - 站点配置行

    private func configRow(_ link: ExternalLink) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: link.tintHex), Color(hex: link.secondaryHex)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 42, height: 42)
                Image(systemName: link.symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(link.title)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                    if link.isPinned {
                        TagBadge(text: "置顶", tint: theme.accent)
                    }
                }
                Text(link.address)
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !link.note.isEmpty {
                    Text(link.note)
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Menu {
                Button {
                    editorTarget = LinkEditorTarget(link: link)
                } label: {
                    Label("编辑", systemImage: "pencil")
                }
                Button {
                    runtime.togglePin(link)
                } label: {
                    Label(link.isPinned ? "取消置顶" : "置顶", systemImage: link.isPinned ? "pin.slash" : "pin")
                }
                Button {
                    runtime.moveLink(link, by: -1)
                } label: {
                    Label("上移", systemImage: "arrow.up")
                }
                .disabled(!runtime.canMove(link, by: -1))
                Button {
                    runtime.moveLink(link, by: 1)
                } label: {
                    Label("下移", systemImage: "arrow.down")
                }
                .disabled(!runtime.canMove(link, by: 1))
                Divider()
                Button(role: .destructive) {
                    pendingDelete = link
                } label: {
                    Label("删除", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(theme.textTertiary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
        }
        .padding(12)
        .background(
            theme.cardFill,
            in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 14), style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 14), style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 14), style: .continuous))
        .onTapGesture {
            Haptics.selection()
            editorTarget = LinkEditorTarget(link: link)
        }
        .accessibilityElement(children: .contain)
    }
}
