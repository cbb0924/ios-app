import SwiftUI

/// 组件编辑器：新建或编辑一个自定义灵动岛组件，顶部实时预览。
///
/// 图标可在「我的 → 图标栏位」新增自定义图标，这里选择使用。
struct IslandEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme

    /// 灵动岛运行时（读取实时读数与可选图标列表）
    @ObservedObject var runtime: IslandRuntime
    /// 是否新建
    let isNew: Bool
    /// 保存回调（新建或更新）
    let onSave: (IslandComponent) -> Void

    @State private var draft: IslandComponent

    init(runtime: IslandRuntime, component: IslandComponent?, onSave: @escaping (IslandComponent) -> Void) {
        let initial = component ?? IslandComponent()
        self.runtime = runtime
        self.isNew = component == nil
        self.onSave = onSave
        _draft = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        previewCard
                        basicCard
                        iconCard
                        if draft.kind == .text || draft.kind == .icons {
                            textCard
                        }
                        if draft.kind == .date || draft.kind == .clock {
                            dateFormatCard
                        }
                        if draft.kind == .countdown {
                            countdownCard
                        }
                        if draft.kind.usesSystemMetrics {
                            metricsCard
                        }
                        paletteCard
                        animationCard
                        saveButton
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(isNew ? "新建组件" : "编辑组件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        Haptics.selection()
                        dismiss()
                    }
                    .foregroundStyle(theme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        save()
                    }
                    .fontWeight(.semibold)
                }
            }
            .tint(theme.accent)
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - 实时预览

    private var previewCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "实时预览", subtitle: "上方为灵动岛紧凑 / 展开态，下方为卡片效果")
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: 12) {
                        IslandMockPill(spec: draft, date: context.date, metrics: runtime.metrics)
                        IslandMockExpanded(spec: draft, date: context.date, metrics: runtime.metrics)
                        IslandCardView(spec: draft, date: context.date, metrics: runtime.metrics)
                            .frame(height: 128)
                    }
                }
            }
        }
    }

    // MARK: - 基础信息

    private var basicCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "基础信息", subtitle: "组件名称会显示在工坊与灵动岛展开态")
                AuroraTextField(placeholder: "组件名称", text: $draft.name)
                VStack(alignment: .leading, spacing: 8) {
                    Text("内容类型")
                        .font(theme.font(.caption, weight: .semibold))
                        .foregroundStyle(theme.textSecondary)
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                        spacing: 8
                    ) {
                        ForEach(IslandContentKind.allCases) { kind in
                            kindButton(kind)
                        }
                    }
                }
                if draft.kind != .icons {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("胶囊布局")
                            .font(theme.font(.caption, weight: .semibold))
                            .foregroundStyle(theme.textSecondary)
                        HStack(spacing: 8) {
                            ForEach(IslandCapsuleLayout.allCases) { layout in
                                layoutButton(layout)
                            }
                        }
                    }
                }
            }
        }
    }

    private func kindButton(_ kind: IslandContentKind) -> some View {
        let selected = draft.kind == kind
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                draft.kind = kind
            }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 15, weight: .semibold))
                Text(kind.title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(selected ? theme.accent : theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                (selected ? theme.accent.opacity(0.14) : theme.track.opacity(0.55)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? theme.accent.opacity(0.5) : theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    /// 胶囊布局选项：图标在左（默认）或图标在右（文字信息在左）
    private func layoutButton(_ layout: IslandCapsuleLayout) -> some View {
        let selected = (draft.capsuleLayout ?? .iconLeading) == layout
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                draft.capsuleLayout = layout
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(layout.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? theme.accent : theme.textPrimary)
                Text(layout.detail)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(selected ? theme.accent.opacity(0.85) : theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                (selected ? theme.accent.opacity(0.12) : theme.track.opacity(0.45)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? theme.accent.opacity(0.5) : theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 图标

    private var iconCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "图标",
                    subtitle: draft.kind == .icons ? "左右各一个图标" : "主图标展示在卡片与灵动岛左侧"
                )
                iconPicker(title: "主图标", selection: $draft.leadingIcon)
                if draft.kind == .icons {
                    iconPicker(title: "副图标", selection: $draft.trailingIcon)
                }
                Text("这里可以选择内置默认图标和你在「我的 → 图标栏位」新增的自定义图标；想新增或更换自己的图标图片，请到「图标栏位」操作。")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func iconPicker(title: String, selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(runtime.iconOptions) { option in
                        iconButton(option, selection: selection)
                    }
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 1)
            }
        }
    }

    private func iconButton(_ option: IslandIconOption, selection: Binding<String>) -> some View {
        let selected = selection.wrappedValue == option.id
        return Button {
            Haptics.selection()
            selection.wrappedValue = option.id
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(selected ? theme.accent.opacity(0.16) : theme.track.opacity(0.5))
                        .frame(width: 44, height: 44)
                    IslandIconView(iconID: option.id, size: 24, tint: theme.accent)
                }
                .overlay(Circle().strokeBorder(selected ? theme.accent : Color.clear, lineWidth: 2))
                Text(option.title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(selected ? theme.accent : theme.textTertiary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 文案

    private var textCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "文案", subtitle: draft.kind == .text ? "显示在卡片与灵动岛上的文字" : "双图标下方的简短说明")
                AuroraTextField(placeholder: draft.kind == .text ? "标题，例如「心想事成」" : "主标题（可选）", text: $draft.title)
                AuroraTextField(placeholder: draft.kind == .text ? "副标题，例如「慢慢来，会很快」" : "副标题（可选）", text: $draft.subtitle)
            }
        }
    }

    // MARK: - 日期格式

    private var dateFormatCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: draft.kind == .clock ? "时间与日期格式" : "日期格式",
                    subtitle: "选择日期在卡片与灵动岛中的显示方式"
                )
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(IslandDateFormat.allCases) { format in
                        formatButton(format)
                    }
                }
            }
        }
    }

    private func formatButton(_ format: IslandDateFormat) -> some View {
        let selected = draft.dateFormat == format
        let sample = format == .timeHMS ? "14:05:32" : format == .timeHM ? "14:05" : format.text(for: Date())
        return Button {
            Haptics.selection()
            draft.dateFormat = format
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(format.title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? theme.accent : theme.textPrimary)
                Text(sample)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(selected ? theme.accent.opacity(0.85) : theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                (selected ? theme.accent.opacity(0.12) : theme.track.opacity(0.45)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? theme.accent.opacity(0.5) : theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 倒计时

    private var countdownCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "倒计时目标", subtitle: "卡片会显示距离目标日期还有多少天")
                DatePicker(
                    "目标日期",
                    selection: $draft.targetDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .font(theme.font(.subheadline, weight: .medium))
                .foregroundStyle(theme.textPrimary)
                .tint(theme.accent)
                AuroraTextField(placeholder: "倒计时说明（可选，例如「距离元旦」）", text: $draft.title)
            }
        }
    }

    // MARK: - 网速 / 内存说明

    private var metricsCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: draft.kind == .network ? "网速读数说明" : "内存读数说明", subtitle: "低频率刷新，不影响日常耗电")
                metricsRow(
                    symbol: "timer",
                    text: "采样频率：每 10 秒一次，实时活动（灵动岛 / 锁屏）每 30 秒同步一次；离开灵动岛模块后自动停止。"
                )
                metricsRow(
                    symbol: draft.kind == .network ? "wifi" : "memorychip",
                    text: draft.kind == .network
                        ? "读取 Wi-Fi 与蜂窝接口的累计收发字节求差值得到上下行速率，不建立网络连接、不产生流量。"
                        : "总内存取设备物理内存，可用内存为系统空闲 + 不活跃 + 可清除内存之和。"
                )
                metricsRow(
                    symbol: "exclamationmark.circle",
                    text: "首次进入模块需要约 10 秒完成两次采样才能得到网速；桌面卡片受系统刷新限制，读数会明显滞后。"
                )
            }
        }
    }

    private func metricsRow(symbol: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 18)
            Text(text)
                .font(theme.font(.caption))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 配色

    private var paletteCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "配色", subtitle: "卡片背景渐变与文字颜色")
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                    spacing: 10
                ) {
                    ForEach(IslandPalette.allCases) { palette in
                        paletteButton(palette)
                    }
                }
            }
        }
    }

    private func paletteButton(_ palette: IslandPalette) -> some View {
        let selected = draft.palette == palette
        return Button {
            Haptics.selection()
            draft.palette = palette
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: palette.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 40, height: 40)
                    Circle()
                        .fill(palette.accentColor)
                        .frame(width: 14, height: 14)
                }
                .overlay(Circle().strokeBorder(selected ? palette.accentColor : theme.cardBorder, lineWidth: selected ? 2.5 : 1))
                .scaleEffect(selected ? 1.06 : 1)
                Text(palette.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? theme.accent : theme.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 留白动效

    /// 胶囊留白动效：紧凑态胶囊长度由系统固定，用轻量动效填充两端没有内容的黑色区域
    private var animationCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "留白动效",
                    subtitle: "紧凑态胶囊长度由系统固定，用轻量动效填充两端留白"
                )
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(IslandAnimationStyle.allCases) { style in
                        animationButton(style)
                    }
                }
                Text(draft.resolvedAnimation.detail + "。留白动效在上方「实时预览」中完整播放；真机灵动岛的中间区域是摄像头开孔，且系统实时活动不支持常驻循环动画（只允许数据更新时 ≤2 秒的过渡），因此真机上主要在数值刷新时看到滚动过渡。开启系统「减弱动态效果」会自动停用。")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func animationButton(_ style: IslandAnimationStyle) -> some View {
        let selected = draft.resolvedAnimation == style
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                draft.animation = style
            }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: style.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? theme.accent : theme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(
                        (selected ? theme.accent.opacity(0.14) : theme.track.opacity(0.45)),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(selected ? theme.accent.opacity(0.55) : theme.cardBorder, lineWidth: 1)
                    )
                Text(style.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? theme.accent : theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityHint(style.detail)
    }

    // MARK: - 保存

    private var saveButton: some View {
        Button {
            save()
        } label: {
            Label(isNew ? "保存并添加到工坊" : "保存修改", systemImage: "checkmark.circle.fill")
        }
        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
    }

    private func save() {
        var component = draft
        let trimmed = component.name.trimmingCharacters(in: .whitespacesAndNewlines)
        component.name = trimmed.isEmpty ? "未命名组件" : trimmed
        Haptics.notify(.success)
        onSave(component)
        dismiss()
    }
}
