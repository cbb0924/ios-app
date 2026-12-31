import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 备份错误

/// 备份文件校验失败时抛出的错误
enum BackupError: LocalizedError {
    case invalidFile
    case wrongModule(expected: String)
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidFile:
            return "备份文件格式不正确，请选择由「小笼包」导出的 JSON 备份文件"
        case .wrongModule(let expected):
            return "这不是「\(expected)」模块的备份文件，请重新选择"
        case .unsupportedVersion(let version):
            return "备份文件版本（v\(version)）过高，当前版本暂不支持"
        }
    }
}

// MARK: - 备份编解码

/// 统一的模块备份格式：
/// `{ app, version, module, exportedAt, payload }`
enum DataBackup {
    static let appName = "小笼包"
    static let currentVersion = 1

    private struct Envelope<Payload: Codable>: Codable {
        let app: String
        let version: Int
        let module: String
        let exportedAt: Date
        let payload: Payload
    }

    private struct Header: Decodable {
        let app: String
        let version: Int
        let module: String
    }

    /// 把某个模块的数据载荷编码成备份文件内容
    static func encode<Payload: Codable>(module: ModuleID, payload: Payload) throws -> Data {
        let envelope = Envelope(
            app: appName,
            version: currentVersion,
            module: module.rawValue,
            exportedAt: Date(),
            payload: payload
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(envelope)
    }

    /// 解析备份文件并校验模块类型，返回其中的数据载荷
    static func decode<Payload: Codable>(_ type: Payload.Type, module: ModuleID, from data: Data) throws -> Payload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let header = try? decoder.decode(Header.self, from: data) else {
            throw BackupError.invalidFile
        }
        guard header.module == module.rawValue else {
            throw BackupError.wrongModule(expected: module.displayName)
        }
        guard header.version <= currentVersion else {
            throw BackupError.unsupportedVersion(header.version)
        }
        do {
            return try decoder.decode(Envelope<Payload>.self, from: data).payload
        } catch {
            throw BackupError.invalidFile
        }
    }
}

// MARK: - 本地持久化

/// 各模块数据在本机的持久化存储（UserDefaults + JSON）。
/// 所有用户自己定义的数据都会实时落盘，重启 App 后仍然保留。
enum ModuleDataStore {
    private static let keyPrefix = "xiaolongbao.module."

    private static func key(for module: ModuleID) -> String {
        keyPrefix + module.rawValue
    }

    static func load<Payload: Decodable>(_ type: Payload.Type, module: ModuleID) -> Payload? {
        guard let data = UserDefaults.standard.data(forKey: key(for: module)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<Payload: Encodable>(_ payload: Payload, module: ModuleID) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        UserDefaults.standard.set(data, forKey: key(for: module))
    }
}

// MARK: - 导入导出文件类型

/// 供 `fileExporter` 导出的 JSON 文档
struct JSONFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - 数据备份卡片（各模块"我的"页签共用）

/// 各模块"我的"页签共用的数据备份区块：
/// 展示当前数据概览，支持导出 JSON 备份与从备份文件恢复。
struct DataBackupCard: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    let module: ModuleID
    let summary: String
    let exportData: () throws -> Data
    let importData: (Data) throws -> Void

    @State private var exportDocument: JSONFileDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var pendingImportData: Data?
    @State private var activeAlert: BackupAlert?

    private enum BackupAlert: Identifiable {
        case confirmImport
        case error(String)

        var id: String {
            switch self {
            case .confirmImport: return "confirmImport"
            case .error(let message): return "error-\(message)"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "数据备份", subtitle: "导出为 JSON 文件备份，或从备份文件恢复")
            AuroraCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(theme.accent.opacity(0.14))
                                .frame(width: 40, height: 40)
                            Image(systemName: "externaldrive.fill.badge.timemachine")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(theme.accent)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("当前数据")
                                .font(theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(theme.textPrimary)
                            Text(summary)
                                .font(theme.font(.caption))
                                .foregroundStyle(theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 10) {
                        Button {
                            exportBackup()
                        } label: {
                            Label("导出备份", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))

                        Button {
                            Haptics.selection()
                            showImporter = true
                        } label: {
                            Label("导入备份", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))
                    }

                    Text("导入会覆盖当前「\(module.displayName)」模块的数据；导出的备份文件可用于换机迁移或日常备份。")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: exportFilename
        ) { result in
            switch result {
            case .success:
                env.toast.show("备份文件已导出", symbol: "checkmark.circle.fill")
            case .failure(let error):
                activeAlert = .error("导出失败：\(error.localizedDescription)")
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImportSelection(result)
        }
        .alert(item: $activeAlert) { alert in
            switch alert {
            case .confirmImport:
                return Alert(
                    title: Text("导入「\(module.displayName)」备份？"),
                    message: Text("将用备份文件中的内容覆盖当前模块的全部数据，此操作不可撤销。"),
                    primaryButton: .destructive(Text("覆盖并导入")) {
                        confirmImport()
                    },
                    secondaryButton: .cancel(Text("取消")) {
                        pendingImportData = nil
                    }
                )
            case .error(let message):
                return Alert(
                    title: Text("操作失败"),
                    message: Text(message),
                    dismissButton: .default(Text("知道了"))
                )
            }
        }
    }

    private var exportFilename: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return "小笼包-\(module.displayName)-\(formatter.string(from: Date()))"
    }

    private func exportBackup() {
        Haptics.selection()
        do {
            let data = try exportData()
            exportDocument = JSONFileDocument(data: data)
            showExporter = true
        } catch {
            activeAlert = .error("导出失败：\(error.localizedDescription)")
        }
    }

    private func handleImportSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            activeAlert = .error("选择文件失败：\(error.localizedDescription)")
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                pendingImportData = data
                activeAlert = .confirmImport
            } catch {
                activeAlert = .error("读取文件失败：\(error.localizedDescription)")
            }
        }
    }

    private func confirmImport() {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            try importData(data)
            Haptics.notify(.success)
            env.toast.show("已恢复「\(module.displayName)」的备份数据", symbol: "tray.and.arrow.down.fill")
        } catch {
            activeAlert = .error(error.localizedDescription)
        }
    }
}
