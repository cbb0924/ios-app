import SwiftUI

/// 新建 / 编辑外链弹层。
///
/// 顶部实时预览卡片效果；可设置名称、网址、备注、图标、配色、是否置顶
/// 与打开网页时是否显示浏览器页眉（顶部「返回 + 标题 + 前进 / 后退 / 刷新」那一行）。
/// 保存后由 `LinkRuntime` 规范化网址、落盘并同步到首页卡片网格。
struct LinkEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: LinkRuntime
    let editing: ExternalLink?

    @State private var title: String
    @State private var address: String
    @State private var note: String
    @State private var symbol: String
    @State private var paletteIndex: Int
    @State private var isPinned: Bool
    @State private var showsHeader: Bool
    @State private var showDeleteConfirm = false

    init(runtime: LinkRuntime, editing: ExternalLink?) {
        self.runtime = runtime
        self.editing = editing
        _title = State(initialValue: editing?.title ?? "")
        _address = State(initialValue: editing?.address ?? "")
        _note = State(initialValue: editing?.note ?? "")
        _symbol = State(initialValue: editing?.symbol ?? LinkPresets.symbols[0])
        _isPinned = State(initialValue: editing?.isPinned ?? false)
        _showsHeader = State(initialValue: editing?.showsHeader ?? true)

        var initialPalette = 0
        if let editing,
           let index = LinkPresets.palettes.firstIndex(where: {
               $0.primary == editing.tintHex && $0.secondary == editing.secondaryHex
           }) {
            initialPalette = index
        }
        _paletteIndex = State(initialValue: initialPalette)
    }

    // MARK: - 派生状态

    private var trimmedAddress: String {
        address.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 规范化后的网址（不合法时为 nil）
    private var normalizedAddress: String? {
        ExternalLink.normalizeAddress(address)
    }

    private var canSave: Bool {
        normalizedAddress != nil
    }

    private var currentPalette: (primary: UInt32, secondary: UInt32) {
        let index = clamp(paletteIndex, lower: 0, upper: LinkPresets.palettes.count - 1)
        return LinkPresets.palettes[index]
    }

    /// 网址输入有内容但不合法时，给出红色提示
    private var addressHint: String? {
        guard !trimmedAddress.isEmpty else { return nil }
        return normalizedAddress == nil ? "网址格式不正确，请输入类似 zhihu.com 的域名或完整链接" : nil
    }

    // MARK: - 视图

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        previewCard
                        inputSection
                        symbolSection
                        paletteSection
                        pinSection
                        headerSection
                        saveButton
                        if editing != nil {
                            deleteButton
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(editing == nil ? "添加外链" : "编辑外链")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
            .confirmationDialog(
                "删除这个外链？",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("删除外链", role: .destructive) {
                    if let editing {
                        runtime.deleteLink(editing)
                    }
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后首页不再显示这个站点，操作不可撤销。")
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - 预览卡片

    private var previewCard: some View {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let hostText: String = {
            if let normalizedAddress, let host = URL(string: normalizedAddress)?.host {
                return host
            }
            return "example.com"
        }()

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: currentPalette.primary), Color(hex: currentPalette.secondary)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 48, height: 48)
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(trimmedTitle.isEmpty ? "网站名称" : trimmedTitle)
                    .font(theme.font(.headline, weight: .semibold))
                    .foregroundStyle(trimmedTitle.isEmpty ? theme.textTertiary : theme.textPrimary)
                    .lineLimit(1)
                if let addressHint {
                    Text(addressHint)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.danger)
                        .lineLimit(2)
                } else {
                    Text(hostText)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if isPinned {
                TagBadge(text: "置顶", tint: theme.accent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            theme.cardFill,
            in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 2, 14), style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(theme.cornerRadius - 2, 14), style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius * 0.7, x: 0, y: 6)
    }

    // MARK: - 名称 / 网址 / 备注

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("名称")
            AuroraTextField(placeholder: "例如：知乎（留空时使用域名）", text: $title)

            fieldLabel("网址")
                .padding(.top, 4)
            AuroraTextField(
                placeholder: "例如：zhihu.com 或 https://example.com",
                text: $address,
                keyboard: .URL,
                autocapitalization: .never,
                autocorrectionDisabled: true
            )
            if let addressHint {
                Text(addressHint)
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }

            fieldLabel("备注（可选）")
                .padding(.top, 4)
            AuroraTextField(placeholder: "一句话说明，例如：工作日查资料", text: $note)
        }
    }

    // MARK: - 图标选择

    private var symbolSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("图标")
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6),
                spacing: 8
            ) {
                ForEach(LinkPresets.symbols, id: \.self) { item in
                    symbolItem(item)
                }
            }
        }
    }

    private func symbolItem(_ item: String) -> some View {
        let selected = item == symbol
        return Button {
            Haptics.selection()
            symbol = item
        } label: {
            Image(systemName: item)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(selected ? theme.onAccent : theme.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    selected
                        ? AnyShapeStyle(theme.gradient)
                        : AnyShapeStyle(theme.track.opacity(0.6)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(selected ? Color.clear : theme.cardBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("图标 \(item)")
    }

    // MARK: - 配色选择

    private var paletteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("配色")
            HStack(spacing: 6) {
                ForEach(LinkPresets.palettes.indices, id: \.self) { index in
                    paletteItem(index)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func paletteItem(_ index: Int) -> some View {
        let palette = LinkPresets.palettes[index]
        let selected = index == paletteIndex
        return Button {
            Haptics.selection()
            paletteIndex = index
        } label: {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: palette.primary), Color(hex: palette.secondary)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 32, height: 32)
                .overlay(
                    Circle()
                        .strokeBorder(selected ? theme.textPrimary : Color.clear, lineWidth: 2)
                )
                .padding(5)
                .overlay(
                    Circle()
                        .strokeBorder(selected ? theme.accent.opacity(0.4) : Color.clear, lineWidth: 1)
                )
                .frame(width: 42, height: 42)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("配色 \(index + 1)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - 置顶开关

    private var pinSection: some View {
        AuroraCard(padding: 14) {
            SidebarToggleRow(
                symbol: "pin.fill",
                title: "置顶到首页最前",
                subtitle: "置顶的站点会排在首页卡片网格的最前面",
                isOn: $isPinned
            )
        }
    }

    // MARK: - 页眉开关

    /// 每个站点单独配置：打开网页时是否显示浏览器自带的页眉（返回 + 标题 + 前进 / 后退 / 刷新一行）
    private var headerSection: some View {
        AuroraCard(padding: 14) {
            SidebarToggleRow(
                symbol: "menubar.rectangle",
                title: "显示页眉",
                subtitle: "打开网页时显示顶部「返回 + 标题 + 后退 / 前进 / 刷新」一行；关闭后网页全屏显示，返回请用侧边栏",
                isOn: $showsHeader
            )
        }
    }

    // MARK: - 保存 / 删除

    private var saveButton: some View {
        Button {
            save()
        } label: {
            Label(editing == nil ? "保存外链" : "保存修改", systemImage: "checkmark.circle.fill")
        }
        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
        .disabled(!canSave)
        .opacity(canSave ? 1 : 0.5)
    }

    private var deleteButton: some View {
        Button {
            Haptics.selection()
            showDeleteConfirm = true
        } label: {
            Label("删除外链", systemImage: "trash.fill")
                .font(theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(theme.danger)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(theme.danger.opacity(0.1), in: Capsule())
                .overlay(Capsule().strokeBorder(theme.danger.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 辅助

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(theme.font(.caption, weight: .semibold))
            .foregroundStyle(theme.textSecondary)
    }

    /// 保存：网址先规范化，标题留空时用域名兜底
    private func save() {
        guard let normalized = normalizedAddress else { return }
        let palette = currentPalette
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if var updated = editing {
            updated.title = trimmedTitle.isEmpty ? ExternalLink.defaultTitle(for: normalized) : trimmedTitle
            updated.address = normalized
            updated.note = trimmedNote
            updated.symbol = symbol
            updated.tintHex = palette.primary
            updated.secondaryHex = palette.secondary
            updated.isPinned = isPinned
            updated.showsHeader = showsHeader
            runtime.updateLink(updated)
        } else {
            runtime.addLink(
                title: trimmedTitle,
                address: normalized,
                note: trimmedNote,
                symbol: symbol,
                tintHex: palette.primary,
                secondaryHex: palette.secondary,
                isPinned: isPinned,
                showsHeader: showsHeader
            )
        }
        Haptics.notify(.success)
        dismiss()
    }
}
