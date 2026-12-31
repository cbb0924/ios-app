import PhotosUI
import SwiftUI
import UIKit

/// 图标库宿主：从环境读取当前模块运行时（导航压栈页面通过它拿到 `IslandRuntime`）。
struct IslandIconLibraryHost: View {
    @EnvironmentObject private var env: AppEnvironment

    var body: some View {
        if let runtime = env.runtime as? IslandRuntime {
            IslandIconLibraryView(runtime: runtime)
        } else {
            Text("请先进入灵动岛模块后再管理图标。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 灵动岛图标栏位管理页（入口：「我的 → 图标栏位」）。
///
/// - 内置 12 个默认图标：只读，不允许删除（标签「默认」）；
/// - 用户从相册新增的自定义图标：可更换图片、重命名、删除（标签「自定义」）；
/// - 被任意组件引用的图标会显示「使用中」标签，且不允许删除。
struct IslandIconLibraryView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: IslandRuntime

    /// 新增图标时选择的相册条目
    @State private var addItem: PhotosPickerItem?
    /// 等待命名的图片
    @State private var pendingAddImage: UIImage?
    /// 弹窗状态
    @State private var showAlert = false
    @State private var alertKind: AlertKind = .add
    @State private var alertTitle = ""
    @State private var nameDraft = ""
    @State private var renameTargetID: String?
    @State private var deleteTarget: IslandCustomIconRecord?
    /// 正在读取相册图片
    @State private var isLoadingImage = false

    private enum AlertKind: Equatable {
        case add
        case rename
        case delete
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            introCard
            addCard
            defaultIconsCard
            customIconsCard
        }
        .onChange(of: addItem) { _, item in
            guard let item else { return }
            loadAddImage(from: item)
        }
        .alert(alertTitle, isPresented: $showAlert) {
            alertActions
        } message: {
            alertMessage
        }
        .onChange(of: showAlert) { _, isShowing in
            // 取消新增命名时丢弃已选图片
            if !isShowing, alertKind == .add {
                pendingAddImage = nil
                addItem = nil
            }
        }
    }

    // MARK: - 说明卡

    private var introCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.stack.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("图标栏位说明")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                }
                tipRow(tag: "默认", text: "内置的 12 个默认图标，始终可用，不允许删除。", tint: theme.textTertiary)
                tipRow(tag: "自定义", text: "从相册新增的图标，可以更换图片、重命名或删除。", tint: theme.accentSecondary)
                tipRow(tag: "使用中", text: "正被组件引用的图标会被锁定，删除前需要先到工坊更换该组件的图标。", tint: theme.accent)
            }
        }
    }

    private func tipRow(tag: String, text: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            TagBadge(text: tag, tint: tint)
            Text(text)
                .font(theme.font(.caption))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 新增图标

    private var addCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "新增图标",
                    subtitle: "从相册选择一张图片，保存为新的自定义图标（不会改动默认图标）"
                )
                PhotosPicker(
                    selection: $addItem,
                    matching: .images,
                    preferredItemEncoding: .compatible
                ) {
                    HStack(spacing: 8) {
                        if isLoadingImage {
                            ProgressView()
                                .controlSize(.small)
                                .tint(theme.accent)
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        Text(isLoadingImage ? "正在读取图片…" : "从相册选择图片")
                            .font(theme.font(.subheadline, weight: .semibold))
                    }
                    .foregroundStyle(theme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(isLoadingImage)
                Text("建议使用正方形、透明底的 PNG；保存时会自动压缩，图标越简洁在灵动岛小尺寸下越清晰。")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 默认图标

    private var defaultIconsCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "默认图标",
                    subtitle: "内置 12 个，不可删除"
                )
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(IslandIconCatalog.options) { option in
                        defaultIconCell(option)
                    }
                }
            }
        }
    }

    private func defaultIconCell(_ option: IslandIconOption) -> some View {
        let usage = runtime.usageCount(forIcon: option.id)
        let hasCustom = runtime.customIcons[option.id] != nil
        return VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(theme.track.opacity(0.5))
                    .frame(width: 46, height: 46)
                IslandIconView(iconID: option.id, size: 24, tint: theme.accent)
            }
            .overlay(alignment: .topTrailing) {
                if usage > 0 {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 9, height: 9)
                        .offset(x: 2, y: -2)
                }
            }
            Text(option.title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
            VStack(spacing: 3) {
                TagBadge(text: "默认", tint: theme.textTertiary)
                if usage > 0 {
                    TagBadge(text: "使用中", tint: theme.accent)
                }
            }
            if hasCustom {
                Button("恢复默认") {
                    runtime.removeCustomIcon(slot: option.id)
                    env.toast.show("「\(option.title)」已恢复默认图标", symbol: "arrow.uturn.backward")
                }
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(theme.track.opacity(0.28), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 自定义图标

    private var customIconsCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "我的图标",
                    subtitle: runtime.customIconRecords.isEmpty ? "还没有自定义图标" : "共 \(runtime.customIconRecords.count) 个，可更换、重命名或删除"
                )
                if runtime.customIconRecords.isEmpty {
                    Text("点击上方「从相册选择图片」新增第一个自定义图标，之后就能在组件编辑器里选用。")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 10) {
                        ForEach(runtime.customIconRecords) { record in
                            CustomIconRow(
                                record: record,
                                usageCount: runtime.usageCount(forIcon: record.id),
                                onRename: { beginRename(record) },
                                onReplace: { image in replace(record, with: image) },
                                onDelete: { requestDelete(record) }
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - 相册与操作

    /// 读取新增图标的图片
    private func loadAddImage(from item: PhotosPickerItem) {
        isLoadingImage = true
        Task {
            let image = await IslandPhotoLoader.loadImage(from: item)
            await MainActor.run {
                isLoadingImage = false
                guard let image else {
                    addItem = nil
                    env.toast.show("图片读取失败，请换一张试试", symbol: "exclamationmark.triangle.fill")
                    return
                }
                pendingAddImage = image
                nameDraft = ""
                alertKind = .add
                alertTitle = "给图标起个名字"
                showAlert = true
            }
        }
    }

    private func beginRename(_ record: IslandCustomIconRecord) {
        renameTargetID = record.id
        nameDraft = record.name
        alertKind = .rename
        alertTitle = "重命名图标"
        showAlert = true
    }

    private func replace(_ record: IslandCustomIconRecord, with image: UIImage) {
        if runtime.replaceCustomIcon(id: record.id, image: image) {
            env.toast.show("已更换「\(record.name)」的图片", symbol: "photo.badge.checkmark")
        } else {
            env.toast.show("图片保存失败，请重试", symbol: "exclamationmark.triangle.fill")
        }
    }

    private func requestDelete(_ record: IslandCustomIconRecord) {
        let usage = runtime.usageCount(forIcon: record.id)
        if usage > 0 {
            Haptics.notify(.warning)
            env.toast.show("「\(record.name)」正被 \(usage) 个组件使用，不能删除", symbol: "lock.fill")
            return
        }
        deleteTarget = record
        alertKind = .delete
        alertTitle = "删除「\(record.name)」？"
        showAlert = true
    }

    @ViewBuilder
    private var alertActions: some View {
        switch alertKind {
        case .add:
            TextField("图标名称（例如「小笼包」）", text: $nameDraft)
            Button("取消", role: .cancel) {}
            Button("添加") {
                guard let image = pendingAddImage else { return }
                if runtime.addCustomIcon(name: nameDraft, image: image) != nil {
                    env.toast.show("已新增图标「\(runtime.customIconRecords.last?.name ?? "我的图标")」", symbol: "photo.badge.plus")
                } else {
                    env.toast.show("图片保存失败，请换一张试试", symbol: "exclamationmark.triangle.fill")
                }
                pendingAddImage = nil
                addItem = nil
            }
        case .rename:
            TextField("图标名称", text: $nameDraft)
            Button("取消", role: .cancel) {}
            Button("保存") {
                if let id = renameTargetID, let record = runtime.customIconRecord(for: id) {
                    runtime.renameCustomIcon(id: id, name: nameDraft)
                    env.toast.show("已重命名为「\(runtime.customIconRecord(for: id)?.name ?? record.name)」", symbol: "pencil")
                }
                renameTargetID = nil
            }
        case .delete:
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                if let target = deleteTarget {
                    if runtime.deleteCustomIcon(id: target.id) {
                        env.toast.show("已删除图标「\(target.name)」", symbol: "trash.fill")
                    } else {
                        env.toast.show("该图标正被组件使用，不能删除", symbol: "lock.fill")
                    }
                }
                deleteTarget = nil
            }
        }
    }

    @ViewBuilder
    private var alertMessage: some View {
        switch alertKind {
        case .add:
            Text("名称最多 12 个字，之后可以随时修改。")
        case .rename:
            Text("名称最多 12 个字，已使用该图标的组件会同步显示新名称。")
        case .delete:
            Text("删除后无法恢复，请确认。")
        }
    }
}

// MARK: - 自定义图标行

/// 单个自定义图标行：预览、标签与更换 / 重命名 / 删除操作。
private struct CustomIconRow: View {
    @Environment(\.auroraTheme) private var theme
    let record: IslandCustomIconRecord
    let usageCount: Int
    let onRename: () -> Void
    let onReplace: (UIImage) -> Void
    let onDelete: () -> Void

    @State private var replaceItem: PhotosPickerItem?
    @State private var isReplacing = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.track.opacity(0.45))
                    .frame(width: 50, height: 50)
                IslandIconView(iconID: record.id, size: 30, tint: theme.accent)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(record.name)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    TagBadge(text: "自定义", tint: theme.accentSecondary)
                    if usageCount > 0 {
                        TagBadge(text: "使用中 · \(usageCount)", tint: theme.accent)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                PhotosPicker(
                    selection: $replaceItem,
                    matching: .images,
                    preferredItemEncoding: .compatible
                ) {
                    actionIcon(isReplacing ? "ellipsis" : "photo.on.rectangle.angled", tint: theme.accent)
                }
                .disabled(isReplacing)

                Button(action: onRename) {
                    actionIcon("pencil", tint: theme.textSecondary)
                }
                .buttonStyle(.plain)

                Button(action: onDelete) {
                    actionIcon("trash", tint: usageCount > 0 ? theme.textTertiary.opacity(0.45) : theme.danger)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(theme.track.opacity(0.28), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onChange(of: replaceItem) { _, item in
            guard let item else { return }
            isReplacing = true
            Task {
                let image = await IslandPhotoLoader.loadImage(from: item)
                await MainActor.run {
                    isReplacing = false
                    replaceItem = nil
                    if let image {
                        onReplace(image)
                    }
                }
            }
        }
    }

    private func actionIcon(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(theme.track.opacity(0.55), in: Circle())
    }
}

// MARK: - 相册图片读取

/// 从 PhotosPicker 选择结果读取图片数据并解码。
enum IslandPhotoLoader {
    /// 优先按原始 Data 读取，兼容 HEIC / PNG / JPEG 等格式
    static func loadImage(from item: PhotosPickerItem) async -> UIImage? {
        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
            return image
        }
        return nil
    }
}
